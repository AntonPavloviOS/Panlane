//
//  AutomaticTrackingTests.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Automatic tracking recovery")
struct AutomaticTrackingTests {

    // MARK: - Nested Types

    private typealias Scene = AppearanceFixture
    private typealias Fixture = RecoveryFixture

    // MARK: - Tests

    @Test("Two losses create three valid sections on the same playback and export timeline")
    func twoReturns() throws {
        var run = try started()
        try lose(&run, at: 1000)
        try skip(&run, frame: Scene.frame([]), at: 1500)
        try skip(&run, frame: Scene.frame([12, 84]), at: 1700)
        try recover(&run, position: 76, at: 2000)
        try lose(&run, at: 3500)
        try recover(&run, position: 48, at: 4100)

        let result = try run.finish(at: Fixture.videoEnd)
        #expect(result.start == .zero)
        #expect(result.end == Fixture.videoEnd)
        #expect(result.endReason == .videoEnd)
        #expect(result.segments.map(\.start) == [.zero, Fixture.time(2000), Fixture.time(4100)])
        #expect(result.segments.map(\.end) == [Fixture.time(1000), Fixture.time(3500), Fixture.videoEnd])
        #expect(result.rect(at: Fixture.time(1000)) == nil)
        #expect(result.rect(at: Fixture.time(1999)) == nil)
        #expect(result.rect(at: Fixture.time(2000)) != nil)
        #expect(result.rect(at: Fixture.time(4000)) == nil)
        #expect(result.rect(at: Fixture.time(4200)) != nil)
        #expect(result.rect(at: Fixture.videoEnd) == nil)

        let preview = try #require(
            ReframingPreview(tracking: result, video: Fixture.video, videoTrackEnd: Fixture.videoEnd)
        )
        #expect(preview.motionRanges.count == 3)
    }

    @Test("Two sightings, an ambiguous frame or a failed restart preserve the previous pass")
    func incompleteReturn() throws {
        var run = try started()
        try lose(&run, at: 1000)
        let partial = try run.finish(at: Fixture.videoEnd)
        #expect(partial.endReason == .subjectLost)
        #expect(partial.end == Fixture.time(1000))
        let frame = try Scene.frame([76])
        try skip(&run, frame: frame, at: 2000)
        try skip(&run, frame: frame, at: 2100)
        try skip(&run, frame: Scene.frame([12, 84]), at: 2200)
        try skip(&run, frame: frame, at: 2300)
        try skip(&run, frame: frame, at: 2400)
        let waiting = try run.finish(at: Fixture.videoEnd)
        #expect(waiting == partial)
        let decision = try run.action(for: frame, at: Fixture.time(2500))
        guard case .restart = decision else {
            Issue.record("Expected a restart after three unambiguous matches")
            return
        }
        try run.append(at: Fixture.time(2500), rect: nil, confidence: 0, frame: frame)
        let failed = try run.finish(at: Fixture.videoEnd)
        #expect(failed == partial)
    }

    @Test("One blank frame is tolerated, a sustained obstruction overrides a stale Vision box")
    func obstruction() throws {
        var run = try started()
        let blank = try Scene.frame([])
        let visible = try Scene.frame([12])
        for (tick, frame) in [(500, blank), (560, visible), (1100, blank), (1300, blank)] {
            let time = Fixture.time(Int64(tick))
            let action = try run.action(for: frame, at: time)
            #expect(action == .track)
            try run.append(at: time, rect: Scene.rect(12), confidence: 0.91, frame: frame)
            if tick == 500 { #expect(run.needsNextSample(after: time)) }
        }
        let partial = try run.finish(at: Fixture.videoEnd)
        #expect(partial.end == Fixture.time(1100))
        #expect(partial.track.samples.last?.frameTime == Fixture.time(560))
        #expect(partial.endReason == .subjectLost)
        try recover(&run, position: 76, at: 3000)
        let complete = try run.finish(at: Fixture.videoEnd)
        #expect(complete.segments.count == 2)
    }

    @Test("A confident switch to a lookalike ends the pass and only the original can restart it")
    func wrongSubject() throws {
        var run = try started(frame: Scene.striped([(12, .lime)]))
        let wrong = try Scene.striped([(78, .orange)])
        let other = Scene.rect(78)
        let jump = Fixture.time(100)
        _ = try run.action(for: nil, at: jump)
        try run.append(at: jump, rect: other, confidence: 0.99, frame: nil)
        #expect(run.needsNextSample(after: jump))

        for tick: Int64 in [140, 220, 300] {
            let time = Fixture.time(tick)
            let action = try run.action(for: wrong, at: time)
            #expect(action == .track)
            try run.append(at: time, rect: other, confidence: 0.99, frame: wrong)
        }
        for tick: Int64 in [400, 500, 600] {
            try skip(&run, frame: wrong, at: tick)
        }
        let partial = try run.finish(at: Fixture.videoEnd)
        #expect(partial.end == jump)
        #expect(partial.endReason == .subjectLost)
        #expect(partial.track.samples.count == 1)

        let both = try Scene.striped([(36, .lime), (78, .orange)])
        try skip(&run, frame: both, at: 700)
        try skip(&run, frame: both, at: 800)
        let time = Fixture.time(900)
        guard case .restart(let found) = try run.action(for: both, at: time) else {
            Issue.record("Expected the original subject to restart tracking")
            return
        }
        #expect(abs(found.normalizedRect.midX - Scene.rect(36).midX) < 0.01)
        try run.append(at: time, rect: found.normalizedRect, confidence: 0.95, frame: both)
        let result = try run.finish(at: Fixture.videoEnd)
        #expect(result.segments.count == 2)
        #expect(result.rect(at: Fixture.time(500)) == nil)
        #expect(result.track.selection.frameTime == Fixture.time(700))
    }

    @Test("A verified fast movement continues the same track on the next sample")
    func verifiedJump() throws {
        var run = try started()
        let next = try Scene.frame([78])
        let jump = Fixture.time(100)
        let confirmed = Fixture.time(140)
        _ = try run.action(for: nil, at: jump)
        try run.append(at: jump, rect: Scene.rect(78), confidence: 0.97, frame: nil)
        #expect(run.needsNextSample(after: jump))
        _ = try run.action(for: next, at: confirmed)
        try run.append(at: confirmed, rect: Scene.rect(78), confidence: 0.97, frame: next)
        #expect(!run.needsNextSample(after: confirmed))
        let result = try run.finish(at: Fixture.videoEnd)
        #expect(result.segments.count == 1)
        #expect(result.track.samples.map(\.frameTime) == [.zero, confirmed])
        #expect(result.rect(at: confirmed) == Scene.rect(78))
    }

    @Test("A brief color mismatch does not split a valid track")
    func temporaryMismatch() throws {
        let visible = try Scene.striped([(12, .lime)])
        let wrong = try Scene.striped([(12, .orange)])
        var run = try started(frame: visible)
        for (tick, frame) in [(500, wrong), (580, visible)] {
            let time = Fixture.time(Int64(tick))
            _ = try run.action(for: frame, at: time)
            try run.append(at: time, rect: Scene.rect(12), confidence: 0.99, frame: frame)
        }
        let result = try run.finish(at: Fixture.videoEnd)
        #expect(result.segments.count == 1)
        #expect(result.track.samples.map(\.frameTime) == [.zero, Fixture.time(580)])
    }

    @Test("An interrupted, stale or implausibly fast sequence must start over")
    func continuity() throws {
        var search = SubjectSearch()
        let nearby = Scene.rect(12)
        let far = Scene.rect(76)
        for (tick, rect) in [(0, nearby), (50, nearby), (100, far), (200, far), (800, far), (900, far)] {
            let result = search.observe(rect, at: Fixture.time(Int64(tick)))
            #expect(result == nil)
        }
        let match = search.observe(far, at: Fixture.time(1000))
        #expect(match?.first.frameTime == Fixture.time(800))
        #expect(match?.latest.frameTime == Fixture.time(1000))
    }

    @Test("Missing subjects trigger a slower search, without stopping the decoder")
    func sampling() throws {
        var run = try started()
        #expect(!run.needsNextSample(after: Fixture.time(100)))
        #expect(run.needsNextSample(after: Fixture.time(400)))
        try lose(&run, at: 1000)
        #expect(run.needsNextSample(after: Fixture.time(1200)))
        let blank = try Scene.frame([])
        try skip(&run, frame: blank, at: 1300)
        #expect(!run.needsNextSample(after: Fixture.time(1330)))
        #expect(run.needsNextSample(after: Fixture.time(1370)))
        try skip(&run, frame: blank, at: 5000)
        #expect(!run.needsNextSample(after: Fixture.time(5100)))
        #expect(run.needsNextSample(after: Fixture.time(5200)))
    }

    @Test("When matching is unsafe, keep the existing partial-track behavior")
    func flatSelection() throws {
        var run = try started(frame: Scene.frame([]))
        #expect(!run.needsNextSample(after: Fixture.time(600)))
        do {
            try lose(&run, at: 1000)
            Issue.record("An uninformative patch must not seed a search")
        } catch ObjectTrackingError.subjectLost(let cutoff, let partial) {
            #expect(cutoff == Fixture.time(1000))
            #expect(partial != nil)
        }
    }

    // MARK: - Private Methods

    private func started(frame: AppearanceFrame? = nil) throws -> AutomaticTracking {
        let rect = Scene.rect(12)
        let selection = try #require(SubjectSelection(normalizedRect: rect, frameTime: .zero))
        var run = AutomaticTracking(selection: selection, duration: Fixture.video.duration, warmupFrames: 0)
        let initial = try frame ?? Scene.frame([12])
        let action = try run.action(for: initial, at: .zero)
        #expect(action == .track)
        try run.append(at: .zero, rect: rect, confidence: 0.95, frame: initial)
        return run
    }

    private func lose(_ run: inout AutomaticTracking, at tick: Int64) throws {
        for time in [Fixture.time(tick), Fixture.time(tick + 200)] {
            let action = try run.action(for: nil, at: time)
            #expect(action == .track)
            try run.append(at: time, rect: nil, confidence: 0, frame: nil)
        }
    }

    private func skip(_ run: inout AutomaticTracking, frame: AppearanceFrame, at tick: Int64) throws {
        let decision = try run.action(for: frame, at: Fixture.time(tick))
        #expect(decision == .skip)
    }

    private func recover(_ run: inout AutomaticTracking, position: Int, at tick: Int64) throws {
        let frame = try Scene.frame([position])
        try skip(&run, frame: frame, at: tick)
        try skip(&run, frame: frame, at: tick + 100)
        let time = Fixture.time(tick + 200)
        guard case .restart(let found) = try run.action(for: frame, at: time) else {
            Issue.record("Expected a new Vision request")
            return
        }
        #expect(found.frameTime == time)
        #expect(abs(found.normalizedRect.midX - Scene.rect(position).midX) < 0.01)
        try run.append(at: time, rect: found.normalizedRect, confidence: 0.96, frame: frame)
    }
}

// MARK: - Vision Frame Preparation

extension AutomaticTrackingTests {

    @Test("Continuous tracking keeps every frame and samples at the existing cadence", arguments: [30, 60])
    func continuousPreparation(rate: Int) throws {
        let rect = Scene.rect(12)
        let frame = try Scene.frame([12])
        let selection = try #require(SubjectSelection(normalizedRect: rect, frameTime: .zero))
        var run = AutomaticTracking(selection: selection, duration: Fixture.video.duration, warmupFrames: 0)
        var sampled: [Int] = []

        for index in 0 ..< (2 * rate) {
            let time = CMTime(value: Int64(index), timescale: Int32(rate))
            let input = try run.prepare(at: time) {
                sampled.append(index)
                return frame
            } makeHandler: {
                index
            }
            let prepared = try #require(input)
            #expect(prepared.handler == index)
            #expect(prepared.restart == nil)
            try run.append(at: time, rect: rect, confidence: 0.95, frame: prepared.appearance)
        }

        let stride = rate * 2 / 5 + 1
        #expect(sampled == [0, stride, 2 * stride, 3 * stride, 4 * stride])
        #expect(run.preparedFrames == 2 * rate)
        #expect(run.skippedFrames == 0)
    }

    @Test("Prepare Vision only for active tracking and the exact frame that confirms a return")
    func preparationDuringRecovery() throws {
        let first = try Scene.frame([12])
        let missing = try Scene.frame([])
        let returned = try Scene.frame([76])
        let selection = try #require(SubjectSelection(normalizedRect: Scene.rect(12), frameTime: .zero))
        var run = AutomaticTracking(selection: selection, duration: Fixture.video.duration, warmupFrames: 0)
        var sampled: [Int64] = []
        var prepared: [Int64] = []
        var restarts: [CMTime] = []

        let times: [Int64] = [0, 1000, 1200] + Array(stride(from: 1300, through: 1800, by: 50))
        for tick in times {
            let time = Fixture.time(tick)
            let input = try run.prepare(at: time) {
                sampled.append(tick)
                if tick == 0 { return first }
                return tick < 1450 ? missing : returned
            } makeHandler: {
                prepared.append(tick)
                return tick
            }

            guard let input else { continue }
            #expect(input.handler == tick)
            if let restart = input.restart { restarts.append(restart.frameTime) }
            let rect: CGRect? = switch tick {
            case 0: Scene.rect(12)
            case 1 ..< 1450: nil
            default: Scene.rect(76)
            }
            try run.append(at: time, rect: rect, confidence: rect == nil ? 0 : 0.95, frame: input.appearance)
        }

        #expect(sampled == [0, 1200, 1300, 1450, 1600, 1750])
        #expect(prepared == [0, 1000, 1200, 1750, 1800])
        #expect(run.preparedFrames == prepared.count)
        #expect(run.skippedFrames == times.count - prepared.count)
        #expect(restarts == [Fixture.time(1750)])
        let result = try run.finish(at: Fixture.videoEnd)
        #expect(result.segments.map(\.start) == [.zero, Fixture.time(1450)])
        #expect(result.segments.first?.end == Fixture.time(1000))
        #expect(result.endReason == .videoEnd)
    }

    @Test("A cancelled pass stops before reading the next appearance sample or scaling a frame")
    func cancelledPreparation() async throws {
        let selected = try Fixture.selection(0, center: 0.4)
        let operation = Task {
            var run = AutomaticTracking(selection: selected, duration: Fixture.videoEnd, warmupFrames: 0)
            withUnsafeCurrentTask { $0?.cancel() }
            _ = try run.prepare(at: .zero) {
                Issue.record("Unexpected pixel sampling")
                return nil
            } makeHandler: {
                Issue.record("Unexpected Vision preparation")
                return 0
            }
        }
        await #expect(throws: CancellationError.self) {
            try await operation.value
        }
    }

    @Test("Only active Vision frames can trigger the native scaling fallback")
    func scalingFailure() throws {
        var run = try started()
        try lose(&run, at: 1000)
        let fail: () throws -> Int = { throw VisionFrameScaler.Failure() }
        let skipped = try run.prepare(at: Fixture.time(1300), sample: { nil }, makeHandler: fail)
        #expect(skipped == nil)
        let result = try run.finish(at: Fixture.videoEnd)
        #expect(result.endReason == .subjectLost)

        var active = try started()
        #expect(throws: VisionFrameScaler.Failure.self) {
            _ = try active.prepare(at: Fixture.time(100), sample: { nil }, makeHandler: fail)
        }
    }
}
