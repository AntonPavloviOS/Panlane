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

    // MARK: - Properties

    let aspectRatio: ReframingAspectRatio

    // The same path is used for playback and export, including both stationary ends.
    let motionRange: CMTimeRange

    // MARK: - Private Properties

    private let timeline: ReframingTimeline
    private let firstCrop: CGRect
    private let lastCrop: CGRect
    private let hasTrailingMedia: Bool

    // MARK: - Computed Properties

    var motionRanges: [CMTimeRange] { timeline.motionRanges }
    var videoTrackEnd: CMTime { timeline.end }

    // MARK: - Initialization

    init?(
        tracking: TrackingTimeline,
        video: ImportedVideo,
        videoTrackEnd: CMTime,
        aspectRatio: ReframingAspectRatio = .nineBySixteen
    ) {
        guard video.duration.isNumeric, videoTrackEnd.isNumeric,
              videoTrackEnd <= video.duration,
              let geometry = ReframingGeometry(displaySize: video.displaySize, aspectRatio: aspectRatio),
              let timeline = ReframingTimeline(
                  tracking: tracking,
                  geometry: geometry,
                  videoTrackEnd: videoTrackEnd
              ),
              let firstCrop = timeline.normalizedCropRect(at: timeline.start),
              let lastCrop = timeline.normalizedCropRect(at: timeline.lastObservationTime) else {
            return nil
        }

        self.aspectRatio = aspectRatio
        motionRange = CMTimeRange(start: timeline.start, end: timeline.lastObservationTime)
        self.timeline = timeline
        self.firstCrop = firstCrop
        self.lastCrop = lastCrop
        hasTrailingMedia = timeline.end < video.duration
    }

    // MARK: - Methods

    @concurrent
    static func prepare(
        tracking: TrackingTimeline,
        video: ImportedVideo,
        aspectRatio: ReframingAspectRatio = .nineBySixteen,
        knownVideoTrackEnd: CMTime? = nil
    ) async throws -> Self {
        let interval = PipelineInterval("PreparePreview")
        defer { interval?.end() }

        try Task.checkCancellation()

        let end: CMTime
        switch tracking.endReason {
        case .videoEnd:
            end = tracking.end
        case .subjectLost:
            // Changing the crop can reuse the video boundary already resolved for this track.
            if let knownVideoTrackEnd {
                end = knownVideoTrackEnd
            } else {
                end = try await VideoFrameReader().videoTrackEnd(in: video, from: tracking.start)
            }
        }

        guard let preview = Self(
            tracking: tracking,
            video: video,
            videoTrackEnd: end,
            aspectRatio: aspectRatio
        ) else {
            try Task.checkCancellation()
            throw ObjectTrackingError.invalidTimeline
        }

        try Task.checkCancellation()
        return preview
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
