//
//  ObjectTrackingService.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import ImageIO
import Vision
#if targetEnvironment(simulator)
import CoreML
#endif

nonisolated struct ObjectTrackingService: ObjectTracking {

    // MARK: - Methods

    @concurrent
    func trackForward(
        in video: ImportedVideo,
        from selection: SubjectSelection,
        onProgress: TrackingProgress? = nil
    ) async throws -> TrackingTimeline {
        let interval = PipelineInterval("TrackSubject")
        defer { interval?.end() }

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

        return try await VisionFrameScaler.withFallback(for: video.naturalSize) { scaler in
            try await readTimeline(
                in: video,
                from: selection,
                orientation: orientation,
                scaler: scaler,
                onProgress: onProgress
            )
        }
    }

    // MARK: - Private Methods

    private func readTimeline(
        in video: ImportedVideo,
        from selection: SubjectSelection,
        orientation: CGImagePropertyOrientation,
        scaler: VisionFrameScaler?,
        onProgress: TrackingProgress?
    ) async throws -> TrackingTimeline {
        let start = selection.frameTime
        let sampler = AppearanceSampler()
        let session = try TrackingSession(selection: selection, duration: video.duration)

        let range: CMTimeRange
        do {
            range = try await VideoFrameReader().readFrames(
                from: video,
                in: CMTimeRange(start: start, end: video.duration),
                onProgress: onProgress,
                prepare: { buffer in
                    let analysisBuffer = try scaler?.scale(buffer) ?? buffer
                    return TrackingInput(
                        handler: ImageRequestHandler(analysisBuffer, orientation: orientation),
                        frame: sampler.sample(buffer, orientation: orientation)
                    )
                },
                onFrame: { time, input in
                    if try await session.process(input, at: time) {
                        sampler.requestNext()
                    }
                }
            )
        } catch VideoFrameReaderError.invalidTimeRange {
            throw ObjectTrackingError.invalidSelectionTime
        } catch VideoFrameReaderError.noFrames {
            throw ObjectTrackingError.noObservations
        }

        return try await session.finish(at: range.end)
    }
}

// MARK: - Tracking Session

private nonisolated struct TrackingInput: Sendable {
    let handler: ImageRequestHandler
    let frame: AppearanceFrame?
}

private actor TrackingSession {

    // MARK: - Private Properties

    private var request: TrackObjectRequest
    private var tracking: AutomaticTracking

    // MARK: - Initialization

    init(selection: SubjectSelection, duration: CMTime) throws {
        let initial = try Self.makeRequest(for: selection)
        request = initial
        tracking = AutomaticTracking(
            selection: selection,
            duration: duration,
            warmupFrames: max(1, Int(initial.minimumLatencyFrameCount))
        )
    }

    // MARK: - Methods

    func process(_ input: TrackingInput, at time: CMTime) async throws -> Bool {
        switch try tracking.action(for: input.frame, at: time) {
        case .skip:
            return tracking.needsNextSample(after: time)
        case .restart(let subject):
            request = try Self.makeRequest(for: subject)
        case .track:
            break
        }

        try Task.checkCancellation()
        let observation: DetectedObjectObservation? = try await input.handler.perform(request)
        try Task.checkCancellation()
        try tracking.append(
            at: time,
            rect: observation.map { VisionObservationMapper.normalizedVideoRect(from: $0) },
            confidence: observation?.confidence ?? 0,
            frame: input.frame
        )
        return tracking.needsNextSample(after: time)
    }

    func finish(at end: CMTime) throws -> TrackingTimeline {
        try tracking.finish(at: end)
    }

    // MARK: - Private Methods

    private static func makeRequest(for selection: SubjectSelection) throws -> TrackObjectRequest {
        let request = TrackObjectRequest(
            detectedObject: VisionObservationMapper.initialObservation(
                for: selection
            ),
            frameAnalysisSpacing: .zero
        )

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

        request.setComputeDevice(cpu, for: .main)
        #endif
        return request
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
              (0 ... 1).contains(confidence) else {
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
