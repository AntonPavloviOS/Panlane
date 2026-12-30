//
//  VideoFrameReader.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import AVFoundation
import CoreVideo

nonisolated struct VideoFrameReader: Sendable {

    // MARK: - Methods

    @concurrent
    func readFrames<Frame: Sendable>(
        from video: ImportedVideo,
        in requestedRange: CMTimeRange,
        onProgress: TrackingProgress? = nil,
        prepare: @escaping @Sendable (CVPixelBuffer) throws -> Frame,
        onFrame: @Sendable (CMTime, Frame) async throws -> Void
    ) async throws -> CMTimeRange {
        defer {
            withExtendedLifetime(video) {}
        }

        try Task.checkCancellation()
        try validateTimeRange(requestedRange, duration: video.duration)

        let asset = AVURLAsset(url: video.url)
        let track = try await videoTrack(in: asset)
        let trackRange = try await track.load(.timeRange)

        try Task.checkCancellation()

        let timeRange = try Self.readingRange(requested: requestedRange, track: trackRange)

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

        let nextFrame = try makeFrameProvider(
            reader: reader,
            output: output,
            prepare: prepare
        )

        var progress = TrackingProgressLimiter(range: timeRange)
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

            if let onProgress, let value = progress.update(at: frameTime) {
                try Task.checkCancellation()
                await onProgress(value)
            }
        }

        try Task.checkCancellation()
        try validateReadingResult(reader, hasFrames: hasFrames)

        return timeRange
    }

    // MARK: - Validation

    static func readingRange(
        requested: CMTimeRange,
        track: CMTimeRange
    ) throws -> CMTimeRange {
        // Keep the selected frame as the anchor. Only the end may move.
        guard requested.isValid, requested.start.isNumeric, requested.end.isNumeric,
              requested.duration > .zero,
              track.isValid, track.start.isNumeric, track.end.isNumeric,
              requested.start >= track.start, requested.start < track.end else {
            throw VideoFrameReaderError.invalidTimeRange
        }

        return requested.intersection(track)
    }

    // MARK: - Private Methods

    private func validateTimeRange(
        _ timeRange: CMTimeRange,
        duration: CMTime
    ) throws {
        guard timeRange.isValid,
              timeRange.start.isNumeric,
              timeRange.duration.isNumeric,
              timeRange.start >= .zero,
              timeRange.duration > .zero,
              timeRange.end <= duration else {
            throw VideoFrameReaderError.invalidTimeRange
        }
    }

    // MARK: - Frame Provider

    private func makeFrameProvider<Frame: Sendable>(
        reader: AVAssetReader,
        output: AVAssetReaderTrackOutput,
        prepare: @escaping @Sendable (CVPixelBuffer) throws -> Frame
    ) throws -> () async throws -> (CMTime, Frame)? {
        let decode: (CMSampleBuffer) throws -> (CMTime, Frame) = { sampleBuffer in
            try decodeFrame(sampleBuffer, prepare: prepare)
        }

        if #available(iOS 26.0, *) {
            let provider = reader.outputProvider(for: output)

            try reader.start()

            return {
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

            return {
                try autoreleasepool {
                    guard let sample = output.copyNextSampleBuffer() else {
                        return nil
                    }

                    return try decode(sample)
                }
            }
        }
    }

    // MARK: - Frame Decoding

    private func decodeFrame<Frame: Sendable>(
        _ sampleBuffer: CMSampleBuffer,
        prepare: @Sendable (CVPixelBuffer) throws -> Frame
    ) throws -> (CMTime, Frame) {
        let frameTime = sampleBuffer.presentationTimeStamp

        guard frameTime.isNumeric else {
            throw VideoFrameReaderError.invalidFrameTime
        }

        guard let pixelBuffer = sampleBuffer.imageBuffer else {
            throw VideoFrameReaderError.invalidFrame
        }

        return (frameTime, try prepare(pixelBuffer))
    }

    // MARK: - Reading Result

    private func validateReadingResult(
        _ reader: AVAssetReader,
        hasFrames: Bool
    ) throws {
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

    /// Resolve the same track bounds after an early stop, without decoding frames again.
    func videoTrackEnd(in video: ImportedVideo, from start: CMTime) async throws -> CMTime {
        try Task.checkCancellation()
        let asset = AVURLAsset(url: video.url)
        let track = try await videoTrack(in: asset)
        let range = try await track.load(.timeRange)
        try Task.checkCancellation()

        return try Self.readingRange(
            requested: CMTimeRange(start: start, end: video.duration),
            track: range
        ).end
    }

    // Tracking and export must agree on the first enabled, playable video track.
    func videoTrack(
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
                    kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            ]
        )
    }
}
