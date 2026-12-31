//
//  ObjectTrackingViewModelTests.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

@MainActor
@Suite("Object Tracking ViewModel", .timeLimit(.minutes(1)))
struct ObjectTrackingViewModelTests {

    // MARK: - Private Properties

    private let service: ControlledTracker
    private let model: ObjectTrackingViewModel
    private let track: SubjectTrack

    private let video = ImportedVideo(
        source: .sample(URL(fileURLWithPath: "/unused.mp4")),
        duration: CMTime(value: 2, timescale: 1),
        naturalSize: CGSize(width: 640, height: 360),
        preferredTransform: .identity,
        nominalFrameRate: 25
    )

    // MARK: - Initialization

    init() throws {
        let service = ControlledTracker()
        self.service = service
        model = ObjectTrackingViewModel(service: service)

        let rect = CGRect(
            x: 0.2,
            y: 0.3,
            width: 0.2,
            height: 0.2
        )

        let selection = try #require(
            SubjectSelection(
                normalizedRect: rect,
                frameTime: .zero
            )
        )

        let sample = try #require(
            TrackingSample(
                frameTime: CMTime(value: 1, timescale: 25),
                normalizedRect: rect,
                confidence: 0.9
            )
        )

        track = try #require(
            SubjectTrack(
                selection: selection,
                samples: [sample]
            )
        )
    }

    // MARK: - Tests

    @Test(
        "Preserves the video track end even when the asset is longer",
        arguments: [Int64(1), 2]
    )
    func completeTrack(endSeconds: Int64) async throws {
        expectIdle()

        let (operation, reply) = try await start()

        let end = CMTime(value: endSeconds, timescale: 1)
        reply.resume(returning: TrackingTimeline(track: track, end: end))

        await operation.wait()

        expectReady(until: end)
    }

    @Test("A partial track ends at the first unreliable frame")
    func partialTrack() async throws {
        let cutoff = CMTime(value: 1, timescale: 1)

        let (operation, reply) = try await start()

        reply.resume(
            throwing: ObjectTrackingError.subjectLost(
                at: cutoff,
                partialTrack: track
            )
        )

        await operation.wait()

        expectReady(until: cutoff, reason: .subjectLost)
    }

    @Test("Preserves errors without a usable track", arguments: [
        ObjectTrackingError.subjectLost(
            at: .zero,
            partialTrack: nil
        ),
        ObjectTrackingError.noObservations,
        ObjectTrackingError.unsupportedOrientation,
    ])
    func preservesError(
        _ error: ObjectTrackingError
    ) async throws {
        let (operation, reply) = try await start()

        reply.resume(throwing: error)

        await operation.wait()

        guard case .failed(let actual) = model.state else {
            Issue.record("Expected a failure")
            return
        }

        #expect((actual as? ObjectTrackingError) == error)
    }

    @Test("Leaving the app marks only the pass that was running")
    func leftForeground() async throws {
        model.didEnterBackground()
        #expect(!model.leftForeground)

        let (operation, reply) = try await start()
        model.didEnterBackground()
        reply.resume(throwing: VideoFrameReaderError.readingFailed)
        await operation.wait()
        #expect(model.leftForeground)

        let (retry, secondReply) = try await start()
        #expect(!model.leftForeground)
        secondReply.resume(throwing: CancellationError())
        await retry.wait()
    }

    @Test("Service cancellation returns to idle")
    func serviceCancellation() async throws {
        let (operation, reply) = try await start()

        reply.resume(throwing: CancellationError())

        await operation.wait()

        expectIdle()
    }

    @Test("Reset cancels tracking and ignores late success")
    func reset() async throws {
        let (operation, reply) = try await start()

        model.reset()

        #expect(operation.isCancelled)
        expectIdle()

        reply.resume(returning: TrackingTimeline(track: track, end: video.duration))

        await operation.wait()

        expectIdle()
    }

    @Test("An earlier failure cannot replace a newer result")
    func latestRequestWins() async throws {
        let (first, oldReply) = try await start()
        let (second, newReply) = try await start()

        #expect(first.isCancelled)
        #expect(!second.isCancelled)

        newReply.resume(returning: TrackingTimeline(track: track, end: video.duration))

        await second.wait()

        expectReady(until: video.duration)

        oldReply.resume(
            throwing: ObjectTrackingError.noObservations
        )

        await first.wait()

        expectReady(until: video.duration)
    }

    @Test("A fallback pass cannot rewind progress or publish after reset")
    func progressDuringRetry() async throws {
        var callbacks = service.callbacks.stream.makeAsyncIterator()
        let (operation, reply) = try await start()
        let callback = await callbacks.next()
        let report = try #require(callback)
        report(0.6)
        report(0.1)
        report(.nan)
        report(1.2)
        #expect(model.progress == 0.6)
        report(0.7)
        #expect(model.progress == 0.7)

        model.reset()
        report(0.9)
        #expect(model.progress == 0)
        reply.resume(throwing: CancellationError())
        await operation.wait()
    }

    @Test("Only callbacks from the active request can update progress")
    func staleProgress() async throws {
        var callbacks = service.callbacks.stream.makeAsyncIterator()
        let (first, oldReply) = try await start()
        let oldCallback = await callbacks.next()
        let oldReport = try #require(oldCallback)
        oldReport(0.5)

        let (second, newReply) = try await start()
        #expect(model.progress == 0)
        let newCallback = await callbacks.next()
        let newReport = try #require(newCallback)
        newReport(0.2)
        oldReport(0.9)
        #expect(model.progress == 0.2)

        oldReply.resume(throwing: CancellationError())
        newReply.resume(returning: TrackingTimeline(track: track, end: video.duration))
        await first.wait()
        await second.wait()
        newReport(0.8)
        #expect(model.progress == 0.2)
        expectReady(until: video.duration)
    }

    // MARK: - Private Methods

    private func start() async throws -> (
        ObjectTrackingViewModel.TrackingOperation,
        ControlledTracker.Reply
    ) {
        var requests = service.channel.stream.makeAsyncIterator()

        let operation = model.startTracking(
            in: video,
            from: track.selection
        )

        #expect(model.isAnalyzing)

        let reply = await requests.next()

        return (operation, try #require(reply))
    }

    private func expectIdle() {
        guard case .idle = model.state else {
            Issue.record("Expected idle state")
            return
        }
    }

    private func expectReady(
        until end: CMTime,
        reason: TrackingTimeline.EndReason = .videoEnd
    ) {
        guard case .ready(let timeline) = model.state else {
            Issue.record("Expected a tracking timeline")
            return
        }

        #expect(
            timeline == TrackingTimeline(
                track: track,
                end: end,
                endReason: reason
            )
        )
    }
}

private nonisolated struct ControlledTracker: ObjectTracking {

    // MARK: - Nested Types

    typealias Reply = CheckedContinuation<TrackingTimeline, any Error>

    // MARK: - Properties

    let channel = AsyncStream<Reply>.makeStream()
    let callbacks = AsyncStream<TrackingProgress>.makeStream()

    // MARK: - Methods

    @concurrent
    func trackForward(
        in video: ImportedVideo,
        from selection: SubjectSelection,
        onProgress: TrackingProgress?
    ) async throws -> TrackingTimeline {
        if let onProgress { callbacks.continuation.yield(onProgress) }
        return try await withCheckedThrowingContinuation { reply in
            channel.continuation.yield(reply)
        }
    }
}
