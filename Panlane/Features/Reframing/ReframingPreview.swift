//
//  ReframingPreview.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreGraphics
import CoreMedia

/// Presentation rules for previewing a forward track on the full playback timeline.
nonisolated struct ReframingPreview: Sendable {

    static let aspectSize = CGSize(width: 9, height: 16)

    // The same path is used for playback and export, including both stationary ends.
    let motionRange: CMTimeRange
    var videoTrackEnd: CMTime { timeline.end }

    private let timeline: ReframingTimeline
    private let firstCrop: CGRect
    private let lastCrop: CGRect
    private let hasTrailingMedia: Bool

    @concurrent
    static func prepare(
        tracking: TrackingTimeline,
        video: ImportedVideo
    ) async throws -> Self {
        try Task.checkCancellation()

        let end: CMTime
        switch tracking.endReason {
        case .videoEnd:
            end = tracking.end
        case .subjectLost:
            end = try await VideoFrameReader().videoTrackEnd(in: video, from: tracking.start)
        }

        guard let preview = Self(
            tracking: tracking,
            video: video,
            videoTrackEnd: end
        ) else {
            throw ObjectTrackingError.invalidTimeline
        }

        try Task.checkCancellation()
        return preview
    }

    init?(tracking: TrackingTimeline, video: ImportedVideo, videoTrackEnd: CMTime) {
        guard video.duration.isNumeric, videoTrackEnd.isNumeric,
              videoTrackEnd <= video.duration,
              let geometry = ReframingGeometry(displaySize: video.displaySize),
              let timeline = ReframingTimeline(
                  tracking: tracking,
                  geometry: geometry,
                  videoTrackEnd: videoTrackEnd
              ),
              let last = tracking.track.samples.last(where: { $0.frameTime < tracking.end }),
              let firstCrop = timeline.normalizedCropRect(at: timeline.start),
              let lastCrop = timeline.normalizedCropRect(at: last.frameTime) else {
            return nil
        }

        motionRange = CMTimeRange(start: timeline.start, end: last.frameTime)
        self.timeline = timeline
        self.firstCrop = firstCrop
        self.lastCrop = lastCrop
        hasTrailingMedia = timeline.end < video.duration
    }

    func isPastVideo(at time: CMTime) -> Bool {
        hasTrailingMedia && time.isNumeric && time >= timeline.end
    }

    /// Place the unmodified player so the normalized crop fills the viewport.
    func playerFrame(at time: CMTime, in viewport: CGSize) -> CGRect {
        guard viewport.width.isFinite, viewport.width > 0,
              viewport.height.isFinite, viewport.height > 0 else {
            return .zero
        }

        // Before selection, keep the initial framing. At EOF the player may show its last frame.
        let fallback = time.isNumeric && time >= timeline.end ? lastCrop : firstCrop
        let crop = timeline.normalizedCropRect(at: time) ?? fallback
        let width = viewport.width / crop.width
        let height = viewport.height / crop.height
        guard width.isFinite, height.isFinite else { return .zero }

        return CGRect(
            x: -crop.minX * width,
            y: -crop.minY * height,
            width: width,
            height: height
        )
    }
}
