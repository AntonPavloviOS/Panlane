//
//  HDVideoEncoder.swift
//  Panlane
//
//  Created by Anton on 12/27/26.
//

import AudioToolbox
import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo

/// A single-pass path for manual 720p exports. Returning nil during setup selects
/// the system export preset. Never start a second encode after processing begins.
@available(iOS 26.0, *)
nonisolated enum HDVideoEncoder {

    // MARK: - Nested Types

    private typealias Sample = CMReadySampleBuffer<CMSampleBuffer.DynamicContent>
    private typealias Provider = AVAssetReaderOutput.Provider<Sample>
    private typealias Receiver = AVAssetWriterInput.SampleBufferReceiver

    // MARK: - Methods

    static func encode(
        asset: AVAsset,
        composition: AVVideoComposition,
        range: CMTimeRange,
        progress: @escaping ExportProgress = { _ in }
    ) async throws -> ExportedVideo? {
        try Task.checkCancellation()
        let trackID = composition.sourceTrackIDForFrameTiming
        guard let track = try await asset.loadTrack(withTrackID: trackID) else { return nil }
        let traits = try await track.load(.mediaCharacteristics)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        guard let settings = videoSettings(
            size: composition.renderSize,
            frameDuration: composition.frameDuration,
            isHDR: traits.contains(.containsHDRVideo),
            audioTrackCount: audioTracks.count
        ) else { return nil }

        let file = try await ExportedVideo()
        try Task.checkCancellation()
        let reader = try AVAssetReader(asset: asset)
        let writer = try AVAssetWriter(outputURL: file.url, fileType: .mp4)
        reader.timeRange = range
        guard writer.canApply(outputSettings: settings, forMediaType: .video) else {
            return nil
        }

        let output = videoOutput(track: track, composition: composition)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.mediaTimeScale = 120_000
        guard reader.canAdd(output), writer.canAdd(input) else { return nil }
        let frames = reader.outputProvider(for: output)
        let picture = writer.inputReceiver(for: input)

        let audio: (Provider, Receiver)?
        if let sound = audioTracks.first {
            guard let pair = try await audioStream(sound, reader: reader, writer: writer) else {
                return nil
            }
            audio = pair
        } else {
            audio = nil
        }

        try await write(
            reader: reader, writer: writer, video: (frames, picture), audio: audio,
            progress: progress
        )
        return file
    }

    // MARK: - Private Methods

    private static func videoOutput(
        track: AVAssetTrack,
        composition: AVVideoComposition
    ) -> AVAssetReaderVideoCompositionOutput {
        let output = AVAssetReaderVideoCompositionOutput(
            videoTracks: [track],
            videoSettings: [
                kCVPixelBufferPixelFormatTypeKey as String:
                    kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            ]
        )
        output.videoComposition = composition
        return output
    }

    // MARK: - Encoding policy

    static func videoSettings(
        size: CGSize,
        frameDuration: CMTime,
        isHDR: Bool,
        audioTrackCount: Int
    ) -> [String: Any]? {
        let supportedSize = ReframingAspectRatio.allCases.contains {
            $0.dimensions(forWidth: 720) == size
        }
        guard supportedSize,
              !isHDR, (0 ... 1).contains(audioTrackCount),
              frameDuration.isNumeric, frameDuration > .zero else { return nil }

        let rate = 1 / frameDuration.seconds
        guard (1 ... 60).contains(rate) else { return nil }

        // Keep the same bits per pixel as the original 720 × 1280 preset.
        let referenceRate = rate > 30 ? 5_000_000 : 3_000_000
        let bitRate = referenceRate * Int(size.height) / 1280
        return [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: Int(size.width),
            AVVideoHeightKey: Int(size.height),
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: bitRate,
                AVVideoExpectedSourceFrameRateKey: Int(rate.rounded()),
            ],
        ]
    }

    // MARK: - Private Methods

    // Preserve AAC packets and their timestamps. Leave other audio layouts to AVFoundation.
    private static func audioStream(
        _ track: AVAssetTrack,
        reader: AVAssetReader,
        writer: AVAssetWriter
    ) async throws -> (Provider, Receiver)? {
        let (enabled, formats, range) = try await track.load(
            .isEnabled, .formatDescriptions, .timeRange
        )
        guard enabled, range.start < reader.timeRange.end, range.end > reader.timeRange.start,
              formats.count == 1, let format = formats.first,
              CMFormatDescriptionGetMediaSubType(format) == kAudioFormatMPEG4AAC else {
            return nil
        }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        let input = AVAssetWriterInput(
            mediaType: .audio, outputSettings: nil, sourceFormatHint: format
        )
        guard reader.canAdd(output), writer.canAdd(input) else { return nil }
        return (reader.outputProvider(for: output), writer.inputReceiver(for: input))
    }

    // MARK: - Writing

    private static func write(
        reader: AVAssetReader,
        writer: AVAssetWriter,
        video: sending (Provider, Receiver),
        audio: (Provider, Receiver)?,
        progress: @escaping ExportProgress
    ) async throws {
        defer {
            if reader.status == .reading { reader.cancelReading() }
            if writer.status == .writing { writer.cancelWriting() }
        }
        try Task.checkCancellation()
        try reader.start()
        try writer.start()
        writer.startSession(atSourceTime: reader.timeRange.start)

        // Both inputs need to make progress while the writer interleaves their samples.
        let range = reader.timeRange
        async let picture: Void = transfer(video, range: range, progress: progress)
        if let audio { try await transfer(audio) }
        try await picture
        try Task.checkCancellation()
        guard reader.status == .completed else {
            throw reader.error ?? VideoExportError.unsupportedExport
        }
        writer.endSession(atSourceTime: reader.timeRange.end)
        await withCheckedContinuation { (completion: CheckedContinuation<Void, Never>) in
            writer.finishWriting { completion.resume() }
        }
        guard writer.status == .completed else {
            throw writer.error ?? VideoExportError.unsupportedExport
        }
    }

    private static func transfer(
        _ stream: (Provider, Receiver),
        range: CMTimeRange? = nil,
        progress: ExportProgress? = nil
    ) async throws {
        let (provider, receiver) = stream
        defer { receiver.finish() }
        var hasSamples = false
        var lastProgress = 0.0
        while true {
            try Task.checkCancellation()
            guard let sample = try await provider.next() else { break }
            try Task.checkCancellation()
            try await receiver.append(sample)
            hasSamples = true
            if let range, let progress, range.duration.seconds > 0 {
                let fraction = (sample.presentationTimeStamp - range.start).seconds / range.duration.seconds
                if fraction.isFinite, fraction - lastProgress >= 0.01 {
                    lastProgress = min(fraction, 0.99)
                    await progress(lastProgress)
                }
            }
        }
        guard hasSamples else { throw VideoExportError.unsupportedExport }
    }
}
