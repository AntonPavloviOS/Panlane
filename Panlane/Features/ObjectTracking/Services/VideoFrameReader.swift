//
//  VideoFrameReader.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import AVFoundation
import CoreVideo

nonisolated struct VideoFrameReader: Sendable {

    // MARK: - Nested Types

    private nonisolated enum DecodedFrame<Frame: Sendable>: Sendable {
        case skipped
        case frame(CMTime, Frame?)
    }

    // MARK: - Methods

    /// Each pass owns its state. Finish one frame before preparing the next.
    @concurrent
    func readFrames<State: Sendable, Frame: Sendable>(
        from video: ImportedVideo,
        in requestedRange: CMTimeRange,
        state: inout State,
        onProgress: TrackingProgress? = nil,
        prepare: @escaping @Sendable (inout State, CMTime, CVPixelBuffer) throws -> Frame?,
        onFrame: @Sendable (inout State, CMTime, Frame) async throws -> Void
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

            guard let decoded = try await nextFrame(&state) else { break }
            try Task.checkCancellation()
            guard case .frame(let frameTime, let frame) = decoded else { continue }

            if let frame { try await onFrame(&state, frameTime, frame) }

            // A search-only frame still advances the reader and the progress indicator.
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

    private func makeFrameProvider<State: Sendable, Frame: Sendable>(
        reader: AVAssetReader,
        output: AVAssetReaderTrackOutput,
        prepare: @escaping @Sendable (inout State, CMTime, CVPixelBuffer) throws -> Frame?
    ) throws -> (inout State) async throws -> DecodedFrame<Frame>? {
        let range = reader.timeRange
        var previous = CMTime.negativeInfinity
        let decode: (inout State, CMSampleBuffer) throws -> DecodedFrame<Frame> = { state, sample in
            guard let time = try frameTime(of: sample, in: range), time > previous else {
                return .skipped
            }
            guard let buffer = sample.imageBuffer else {
                throw VideoFrameReaderError.invalidFrame
            }

            previous = time
            return .frame(time, try prepare(&state, time, buffer))
        }

        if #available(iOS 26.0, *) {
            let provider = reader.outputProvider(for: output)

            try reader.start()

            return { state in
                guard let sample = try await provider.next() else {
                    return nil
                }

                return try sample.withUnsafeSampleBuffer {
                    try decode(&state, $0)
                }
            }
        } else {
            output.alwaysCopiesSampleData = false
            reader.add(output)

            guard reader.startReading() else {
                throw reader.error
                    ?? VideoFrameReaderError.cannotStartReading
            }

            return { state in
                try autoreleasepool {
                    guard let sample = output.copyNextSampleBuffer() else {
                        return nil
                    }

                    return try decode(&state, sample)
                }
            }
        }
    }

    // MARK: - Frame Timing

    private func frameTime(of sample: CMSampleBuffer, in range: CMTimeRange) throws -> CMTime? {
        let start = sample.presentationTimeStamp
        guard start.isNumeric else { throw VideoFrameReaderError.invalidFrameTime }
        return Self.presentationTime(start: start, duration: sample.duration, in: range)
    }

    // MARK: - Methods

    static func presentationTime(start: CMTime, duration: CMTime, in range: CMTimeRange) -> CMTime? {
        guard start < range.end else { return nil }
        guard start < range.start else { return start }

        guard duration.isNumeric, CMTimeAdd(start, duration) > range.start else { return nil }
        return range.start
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

    func bounds(of video: ImportedVideo) async throws -> (start: CMTime, end: CMTime) {
        try Task.checkCancellation()
        let asset = AVURLAsset(url: video.url)
        let track = try await videoTrack(in: asset)
        let range = try await track.load(.timeRange)
        try Task.checkCancellation()

        let start = max(.zero, range.start)
        let end = min(video.duration, range.end)
        guard start.isNumeric, end.isNumeric, start < end else {
            throw VideoFrameReaderError.invalidTimeRange
        }
        return (start, end)
    }

    func videoTrack(
        in asset: AVURLAsset
    ) async throws -> AVAssetTrack {
        let tracks = try await asset.loadTracks(
            withMediaType: .video
        )

        try Task.checkCancellation()

        guard let track = try await tracks.firstPlayable() else {
            throw VideoFrameReaderError.missingVideoTrack
        }

        return track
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
