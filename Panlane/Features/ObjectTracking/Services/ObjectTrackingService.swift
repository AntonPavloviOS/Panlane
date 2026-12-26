//
//  ObjectTrackingService.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
#if targetEnvironment(simulator)
import CoreML
#endif
import Vision

nonisolated struct ObjectTrackingService: ObjectTracking {

    @concurrent
    func trackForward(
        in video: ImportedVideo,
        from selection: SubjectSelection
    ) async throws -> TrackingTimeline {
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

        let session = try TrackingSession(selection: selection)

        let range: CMTimeRange
        do {
            range = try await VideoFrameReader().readFrames(
                from: video,
                in: CMTimeRange(start: start, end: video.duration),
                prepare: { buffer in
                    ImageRequestHandler(buffer, orientation: orientation)
                },
                onFrame: { time, handler in
                    try await session.process(handler, at: time)
                }
            )
        } catch VideoFrameReaderError.invalidTimeRange {
            throw ObjectTrackingError.invalidSelectionTime
        } catch VideoFrameReaderError.noFrames {
            throw ObjectTrackingError.noObservations
        }

        let track = try await session.finish(at: range.end)
        return TrackingTimeline(track: track, end: range.end)
    }
}

// MARK: - Tracking Session

private actor TrackingSession {

    private var request: TrackObjectRequest
    private var builder: ForwardTrackBuilder

    init(selection: SubjectSelection) throws {
        let request = TrackObjectRequest(
            detectedObject: VisionObservationMapper.initialObservation(
                for: selection
            ),
            frameAnalysisSpacing: .zero
        )

        builder = ForwardTrackBuilder(
            selection: selection,
            warmupFrames: max(1, Int(request.minimumLatencyFrameCount))
        )

        self.request = request

        #if targetEnvironment(simulator)
        // Automatic device selection can crash Vision on the
        // first frame in Simulator.
        let devices = MLComputeDevice.allComputeDevices

        guard let cpu = devices.first(where: {
            if case .cpu = $0 { return true }
            return false
        }) else {
            throw VisionError.unsupportedComputeDevice(
                "CPU unavailable in Simulator"
            )
        }

        self.request.setComputeDevice(cpu, for: .main)
        #endif
    }

    func process(
        _ handler: ImageRequestHandler,
        at time: CMTime
    ) async throws {
        try Task.checkCancellation()

        let observation: DetectedObjectObservation? =
            try await handler.perform(request)

        try Task.checkCancellation()

        try builder.append(
            at: time,
            rect: observation.map {
                VisionObservationMapper.normalizedVideoRect(from: $0)
            },
            confidence: observation?.confidence ?? 0
        )
    }

    func finish(at end: CMTime) throws -> SubjectTrack {
        try Task.checkCancellation()
        return try builder.finish(at: end)
    }
}

// MARK: - Forward Track Builder

nonisolated struct ForwardTrackBuilder {

    // MARK: - Configuration

    private static let minimumConfidence: Float = 0.10

    private static let lossDelay = CMTime(
        value: 1,
        timescale: 5
    )

    // MARK: - Properties

    private let selection: SubjectSelection
    private let warmupFrames: Int

    private var frameCount = 0
    private var lastFrameTime: CMTime?
    private var weakSince: CMTime?
    private var samples: [TrackingSample] = []

    // MARK: - Initialization

    init(
        selection: SubjectSelection,
        warmupFrames: Int = 0
    ) {
        self.selection = selection
        self.warmupFrames = warmupFrames
    }

    // MARK: - Sample Processing

    mutating func append(
        at time: CMTime,
        rect: CGRect?,
        confidence: Float
    ) throws {
        guard time.isNumeric,
              time >= selection.frameTime else {
            throw ObjectTrackingError.invalidTimeline
        }

        if let lastFrameTime, time <= lastFrameTime {
            throw ObjectTrackingError.invalidTimeline
        }

        guard confidence.isFinite,
              (0...1).contains(confidence) else {
            throw ObjectTrackingError.invalidObservation(
                at: time
            )
        }

        lastFrameTime = time
        frameCount += 1

        if samples.isEmpty,
           frameCount <= warmupFrames,
           rect == nil || confidence == 0 {
            return
        }

        // A reliable frame must not erase a gap that already reached the limit.
        try checkLoss(at: time)

        let bounds = CGRect(
            x: 0,
            y: 0,
            width: 1,
            height: 1
        )

        let visibleRect = rect?.intersection(bounds) ?? .null

        guard confidence >= Self.minimumConfidence,
              !visibleRect.isEmpty else {
            if weakSince == nil {
                weakSince = time
            }

            return
        }

        guard let sample = TrackingSample(
            frameTime: time,
            normalizedRect: visibleRect,
            confidence: confidence
        ) else {
            throw ObjectTrackingError.invalidObservation(
                at: time
            )
        }

        weakSince = nil
        samples.append(sample)
    }

    // MARK: - Completion

    func finish(at end: CMTime) throws -> SubjectTrack {
        try checkLoss(at: end)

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

    // MARK: - Tracking Loss

    private func checkLoss(at time: CMTime) throws {
        guard let weakSince,
              CMTimeSubtract(time, weakSince) >= Self.lossDelay else {
            return
        }

        // End the track at the first unreliable frame
        // once the loss has been confirmed.
        throw ObjectTrackingError.subjectLost(
            at: weakSince,
            partialTrack: SubjectTrack(
                selection: selection,
                samples: samples
            )
        )
    }
}
