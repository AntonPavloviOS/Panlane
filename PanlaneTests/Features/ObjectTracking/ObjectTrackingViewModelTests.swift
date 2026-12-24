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

    @Test("A complete track ends at the video duration")
    func completeTrack() async throws {
        expectIdle()

        let (operation, reply) = try await start()

        reply.resume(returning: track)

        await operation.wait()

        expectReady(until: video.duration)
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

        expectReady(until: cutoff)
    }

    @Test("Preserves errors without a usable track", arguments: [
        ObjectTrackingError.subjectLost(
            at: .zero,
            partialTrack: nil
        ),
        ObjectTrackingError.noObservations,
        ObjectTrackingError.unsupportedOrientation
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

        reply.resume(returning: track)

        await operation.wait()

        expectIdle()
    }

    @Test("An earlier failure cannot replace a newer result")
    func latestRequestWins() async throws {
        let (first, oldReply) = try await start()
        let (second, newReply) = try await start()

        #expect(first.isCancelled)
        #expect(!second.isCancelled)

        newReply.resume(returning: track)

        await second.wait()

        expectReady(until: video.duration)

        oldReply.resume(
            throwing: ObjectTrackingError.noObservations
        )

        await first.wait()

        expectReady(until: video.duration)
    }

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

    private func expectReady(until end: CMTime) {
        guard case .ready(let timeline) = model.state else {
            Issue.record("Expected a tracking timeline")
            return
        }

        #expect(
            timeline == TrackingTimeline(
                track: track,
                end: end
            )
        )
    }
}

private nonisolated struct ControlledTracker: ObjectTracking {

    typealias Reply = CheckedContinuation<SubjectTrack, any Error>

    let channel = AsyncStream<Reply>.makeStream()

    @concurrent
    func trackForward(
        in video: ImportedVideo,
        from selection: SubjectSelection
    ) async throws -> SubjectTrack {
        try await withCheckedThrowingContinuation { reply in
            channel.continuation.yield(reply)
        }
    }
}
