//
//  VideoFrameReader.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import AVFoundation
import CoreVideo

nonisolated struct VideoFrameReader: Sendable {

    @concurrent
    func readFrames<Frame: Sendable>(
        from video: ImportedVideo,
        in timeRange: CMTimeRange,
        prepare: @escaping @Sendable (CVPixelBuffer) throws -> Frame,
        onFrame: @Sendable (CMTime, Frame) async throws -> Void
    ) async throws {
        defer {
            withExtendedLifetime(video) {}
        }

        try Task.checkCancellation()

        guard timeRange.isValid,
              timeRange.start.isNumeric,
              timeRange.duration.isNumeric,
              timeRange.start >= .zero,
              timeRange.duration > .zero,
              timeRange.end <= video.duration else {
            throw VideoFrameReaderError.invalidTimeRange
        }

        let asset = AVURLAsset(url: video.url)
        let track = try await videoTrack(in: asset)

        try Task.checkCancellation()

        let reader = try AVAssetReader(asset: asset)
        let output = makeOutput(for: track)

        guard reader.canAdd(output) else {
            throw VideoFrameReaderError.cannotAddOutput
        }

        reader.timeRange = timeRange

        defer {
            if reader.status == .reading {
                reader.cancelReading()
            }
        }

        let decode: (CMSampleBuffer) throws -> (CMTime, Frame) = {
            sampleBuffer in

            let frameTime = sampleBuffer.presentationTimeStamp

            guard frameTime.isNumeric else {
                throw VideoFrameReaderError.invalidFrameTime
            }

            guard let pixelBuffer = sampleBuffer.imageBuffer else {
                throw VideoFrameReaderError.invalidFrame
            }

            return (frameTime, try prepare(pixelBuffer))
        }

        let nextFrame: () async throws -> (CMTime, Frame)?

        if #available(iOS 26.0, *) {
            let provider = reader.outputProvider(for: output)

            try reader.start()

            nextFrame = {
                guard let sample = try await provider.next() else {
                    return nil
                }

                return try sample.withUnsafeSampleBuffer {
                    try decode($0)
                }
            }
        } else {
            output.alwaysCopiesSampleData = false
            reader.add(output)

            guard reader.startReading() else {
                throw reader.error
                    ?? VideoFrameReaderError.cannotStartReading
            }

            nextFrame = {
                try autoreleasepool {
                    guard let sample = output.copyNextSampleBuffer() else {
                        return nil
                    }

                    return try decode(sample)
                }
            }
        }

        var hasFrames = false

        while true {
            try Task.checkCancellation()

            guard let (frameTime, frame) = try await nextFrame() else {
                break
            }

            try Task.checkCancellation()

            guard frameTime >= timeRange.start,
                  frameTime < timeRange.end else {
                continue
            }

            try await onFrame(frameTime, frame)

            hasFrames = true
        }

        try Task.checkCancellation()

        switch reader.status {
        case .completed:
            guard hasFrames else {
                throw VideoFrameReaderError.noFrames
            }

        case .cancelled:
            throw CancellationError()

        case .failed:
            throw reader.error
                ?? VideoFrameReaderError.readingFailed

        default:
            throw VideoFrameReaderError.readingFailed
        }
    }

    // MARK: - Video Track

    private func videoTrack(
        in asset: AVURLAsset
    ) async throws -> AVAssetTrack {
        let tracks = try await asset.loadTracks(
            withMediaType: .video
        )

        try Task.checkCancellation()

        for track in tracks {
            let (isEnabled, isPlayable) = try await track.load(
                .isEnabled,
                .isPlayable
            )

            try Task.checkCancellation()

            if isEnabled && isPlayable {
                return track
            }
        }

        throw VideoFrameReaderError.missingVideoTrack
    }

    // MARK: - Output

    private func makeOutput(
        for track: AVAssetTrack
    ) -> AVAssetReaderTrackOutput {
        AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String:
                    kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
            ]
        )
    }
}
