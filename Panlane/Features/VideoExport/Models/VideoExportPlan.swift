//
//  VideoExportPlan.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreGraphics
import CoreMedia

/// All times are on the source asset's clock, including on tracks with a delayed start.
nonisolated struct VideoExportPlan: Sendable {

    // MARK: - Properties

    let renderSize: CGSize
    let canPassThrough: Bool
    let timeRange: CMTimeRange
    let frameDuration: CMTime

    // MARK: - Private Properties

    private let preview: ReframingPreview
    private let displaySize: CGSize
    private let orientation: CGAffineTransform

    // MARK: - Initialization

    init?(
        video: ImportedVideo,
        preview: ReframingPreview,
        trackRange: CMTimeRange,
        quality: VideoExportQuality = .automatic
    ) {
        let bounds = CGRect(origin: .zero, size: video.naturalSize)
            .applying(video.preferredTransform)
            .standardized

        guard let size = quality.renderSize(for: bounds.size, aspectRatio: preview.aspectRatio),
              bounds.minX.isFinite, bounds.minY.isFinite,
              VideoOrientationMapper.orientation(for: video.preferredTransform) != nil,
              video.duration.isNumeric, video.duration > .zero,
              trackRange.isValid, trackRange.start.isNumeric, trackRange.end.isNumeric else {
            return nil
        }

        let start = max(.zero, trackRange.start)
        let end = min(video.duration, trackRange.end)
        guard start < end, start <= preview.motionRange.start,
              end == preview.videoTrackEnd else {
            return nil
        }

        renderSize = size
        // A matching full frame leaves no room for camera motion. Never pass through
        // a delayed track or an audio tail, even if the pixel dimensions match.
        canPassThrough = size == bounds.size && trackRange.start == .zero &&
            trackRange.end == video.duration
        timeRange = CMTimeRange(start: start, end: end)
        let rate = Double(video.nominalFrameRate)
        let fallbackRate = rate.isFinite && (1 ... 240).contains(rate) ? rate : 30
        frameDuration = CMTime(seconds: 1 / fallbackRate, preferredTimescale: 120_000)
        self.preview = preview
        displaySize = bounds.size
        orientation = video.preferredTransform.concatenating(
            CGAffineTransform(translationX: -bounds.minX, y: -bounds.minY)
        )
    }

    // MARK: - Methods

    /// Map encoded pixels into the same viewport used by the preview.
    func transform(at time: CMTime) -> CGAffineTransform {
        let frame = preview.playerFrame(at: time, in: renderSize)
        let scale = CGAffineTransform(
            scaleX: frame.width / displaySize.width,
            y: frame.height / displaySize.height
        )
        let offset = CGAffineTransform(translationX: frame.minX, y: frame.minY)
        return orientation.concatenating(scale).concatenating(offset)
    }

    /// Sample camera motion independently of the source frame rate. AVFoundation
    /// interpolates between these positions at the actual source timestamps.
    func forEachRamp(
        _ append: (CMTimeRange, CGAffineTransform, CGAffineTransform) -> Void
    ) throws {
        try Task.checkCancellation()
        // Only a source matching the chosen aspect ratio has no room to pan.
        if preview.aspectRatio.matches(displaySize) {
            let still = transform(at: timeRange.start)
            append(timeRange, still, still)
            return
        }

        let step = CMTime(value: 1, timescale: 60)
        var cursor = timeRange.start
        var previous = transform(at: cursor)

        // Use the exact boundaries of each pan. Collapse gaps to stationary instructions.
        for range in preview.motionRanges {
            try Task.checkCancellation()
            var sample = range.start
            let last = range.end
            while sample < last {
                try Task.checkCancellation()
                let next = min(CMTimeAdd(sample, step), last)
                guard next.isNumeric, next > sample else {
                    throw VideoExportError.invalidTimeline
                }

                let current = transform(at: next)
                if current != previous {
                    if cursor < sample {
                        append(segment(from: cursor, to: sample), previous, previous)
                    }

                    append(segment(from: sample, to: next), previous, current)
                    cursor = next
                    previous = current
                }
                sample = next
            }
        }

        try Task.checkCancellation()
        // A stationary video needs only one ramp, regardless of its duration.
        if cursor < timeRange.end {
            append(segment(from: cursor, to: timeRange.end), previous, previous)
        }
    }

    // MARK: - Private Methods

    private func segment(from start: CMTime, to end: CMTime) -> CMTimeRange {
        var range = CMTimeRange(start: start, end: end)
        while range.end > end, range.duration > .zero {
            range.duration = CMTimeSubtract(
                range.duration,
                CMTime(value: 1, timescale: range.duration.timescale)
            )
        }
        return range
    }
}
