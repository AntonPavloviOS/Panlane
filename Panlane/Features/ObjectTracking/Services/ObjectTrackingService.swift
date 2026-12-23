//
//  ObjectTrackingService.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import Vision

nonisolated struct ObjectTrackingService: ObjectTracking {

    @concurrent
    func trackForward(
        in video: ImportedVideo,
        from selection: SubjectSelection
    ) async throws -> SubjectTrack {
        try Task.checkCancellation()

        let start = selection.frameTime

        guard start.isNumeric, start >= .zero,
              video.duration.isNumeric, start < video.duration else {
            throw ObjectTrackingError.invalidSelectionTime
        }

        guard let orientation = VideoOrientationMapper.orientation(
            for: video.preferredTransform
        ) else {
            throw ObjectTrackingError.unsupportedOrientation
        }

        let session = TrackingSession(selection: selection)

        try await VideoFrameReader().readFrames(
            from: video,
            in: CMTimeRange(start: start, end: video.duration),
            prepare: { buffer in
                ImageRequestHandler(buffer, orientation: orientation)
            },
            onFrame: { time, handler in
                try await session.process(handler, at: time)
            }
        )

        return try await session.finish()
    }
}

// MARK: - Tracking Session

private actor TrackingSession {

    private let selection: SubjectSelection
    private let request: TrackObjectRequest
    private var frameCount = 0
    private var samples: [TrackingSample] = []

    init(selection: SubjectSelection) {
        self.selection = selection
        request = TrackObjectRequest(
            detectedObject: VisionObservationMapper.initialObservation(
                for: selection
            ),
            frameAnalysisSpacing: .zero
        )
    }

    func process(
        _ handler: ImageRequestHandler,
        at time: CMTime
    ) async throws {
        try Task.checkCancellation()

        let observation: DetectedObjectObservation? =
            try await handler.perform(request)

        try Task.checkCancellation()
        frameCount += 1

        guard let observation, observation.confidence != 0 else {
            // Allow the request to initialize before declaring a loss.
            let warmupFrames = max(1, request.minimumLatencyFrameCount)

            if samples.isEmpty && frameCount <= warmupFrames {
                return
            }

            throw subjectLost(at: time)
        }

        let rect = VisionObservationMapper.normalizedVideoRect(
            from: observation
        )

        let visibleRect = rect.intersection(
            CGRect(x: 0, y: 0, width: 1, height: 1)
        )

        guard !visibleRect.isEmpty else {
            throw subjectLost(at: time)
        }

        guard let sample = TrackingSample(
            frameTime: time,
            normalizedRect: visibleRect,
            confidence: observation.confidence
        ) else {
            throw ObjectTrackingError.invalidObservation(at: time)
        }

        if let last = samples.last, time <= last.frameTime {
            throw ObjectTrackingError.invalidTimeline
        }

        samples.append(sample)
    }

    func finish() throws -> SubjectTrack {
        try Task.checkCancellation()

        guard !samples.isEmpty else {
            throw ObjectTrackingError.noObservations
        }

        guard let track = SubjectTrack(
            selection: selection,
            samples: samples
        ) else {
            throw ObjectTrackingError.invalidTimeline
        }

        return track
    }

    private func subjectLost(at time: CMTime) -> ObjectTrackingError {
        .subjectLost(
            at: time,
            partialTrack: SubjectTrack(
                selection: selection,
                samples: samples
            )
        )
    }
}
