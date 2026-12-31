//
//  ObjectTrackingService.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import ImageIO
import os
import Vision
#if targetEnvironment(simulator)
import CoreML
#endif

nonisolated struct ObjectTrackingService: ObjectTracking {

    // MARK: - Static Properties

    private static let events = OSSignposter(
        subsystem: Bundle.main.bundleIdentifier ?? "Panlane",
        category: "PanlaneVision"
    )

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
        let session = try TrackingSession(selection: selection)
        var tracking = AutomaticTracking(
            selection: selection,
            duration: video.duration,
            warmupFrames: session.warmupFrames
        )

        let range: CMTimeRange
        do {
            range = try await VideoFrameReader().readFrames(
                from: video,
                in: CMTimeRange(start: start, end: video.duration),
                state: &tracking,
                onProgress: onProgress,
                prepare: { tracking, time, buffer -> AutomaticTracking.PreparedFrame<ImageRequestHandler>? in
                    try tracking.prepare(at: time) {
                        AppearanceFrame(buffer: buffer, orientation: orientation)
                    } makeHandler: {
                        let analysisBuffer = try scaler?.scale(buffer) ?? buffer
                        return ImageRequestHandler(analysisBuffer, orientation: orientation)
                    }
                },
                onFrame: { tracking, time, input in
                    let observation = try await session.perform(input)
                    try Task.checkCancellation()
                    try tracking.append(
                        at: time,
                        rect: observation.rect,
                        confidence: observation.confidence,
                        frame: input.appearance
                    )
                }
            )
        } catch VideoFrameReaderError.invalidTimeRange {
            throw ObjectTrackingError.invalidSelectionTime
        } catch VideoFrameReaderError.noFrames {
            throw ObjectTrackingError.noObservations
        }

        let result = try tracking.finish(at: range.end)
        let prepared = tracking.preparedFrames
        let skipped = tracking.skippedFrames
        Self.events.emitEvent(
            "VisionFrameCounts",
            "prepared=\(prepared, privacy: .public) skipped=\(skipped, privacy: .public)"
        )
        return result
    }
}

// MARK: - Tracking Session

private actor TrackingSession {

    // MARK: - Properties

    nonisolated let warmupFrames: Int

    // MARK: - Private Properties

    private var request: TrackObjectRequest

    // MARK: - Initialization

    init(selection: SubjectSelection) throws {
        let initial = try Self.makeRequest(for: selection)
        request = initial
        warmupFrames = max(1, Int(initial.minimumLatencyFrameCount))
    }

    // MARK: - Methods

    func perform(
        _ input: AutomaticTracking.PreparedFrame<ImageRequestHandler>
    ) async throws -> (rect: CGRect?, confidence: Float) {
        try Task.checkCancellation()
        if let subject = input.restart {
            request = try Self.makeRequest(for: subject)
        }
        let observation: DetectedObjectObservation? = try await input.handler.perform(request)
        return (
            observation.map { VisionObservationMapper.normalizedVideoRect(from: $0) },
            observation?.confidence ?? 0
        )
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
