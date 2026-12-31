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

    // MARK: - Nested Types

    private nonisolated struct Request: Sendable {
        let video: ImportedVideo
        let selection: SubjectSelection
        let end: CMTime
        let orientation: CGImagePropertyOrientation
    }

    // MARK: - Static Properties

    private static let events = OSSignposter(
        subsystem: Diagnostics.subsystem,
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

        let bounds = try await VideoFrameReader().bounds(of: video)
        guard let subject = selection.anchored(from: bounds.start, to: bounds.end) else {
            throw ObjectTrackingError.invalidSelectionTime
        }

        let request = Request(video: video, selection: subject, end: bounds.end, orientation: orientation)
        return try await VisionFrameScaler.withFallback(for: video.naturalSize) { scaler in
            try await readTimeline(request, scaler: scaler, onProgress: onProgress)
        }
    }

    // MARK: - Private Methods

    private func readTimeline(
        _ request: Request,
        scaler: VisionFrameScaler?,
        onProgress: TrackingProgress?
    ) async throws -> TrackingTimeline {
        let orientation = request.orientation
        let session = try TrackingSession(selection: request.selection)
        var tracking = AutomaticTracking(
            selection: request.selection,
            duration: request.video.duration,
            warmupFrames: session.warmupFrames
        )

        do {
            _ = try await VideoFrameReader().readFrames(
                from: request.video,
                in: CMTimeRange(start: request.selection.frameTime, end: request.end),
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

        let result = try tracking.finish(at: request.end)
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
