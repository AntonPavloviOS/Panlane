//
//  TimelineScrubbingTests.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

@MainActor
@Suite("Frames follow the playback slider", .timeLimit(.minutes(1)))
struct TimelineScrubbingTests {

    // MARK: - Private Properties

    private let driver: ControlledPlaybackDriver
    private let model: VideoPlaybackViewModel

    // MARK: - Initialization

    init() {
        let player = ControlledPlaybackDriver()
        driver = player
        model = VideoPlaybackViewModel(
            video: ImportedVideo(
                source: .sample(URL(filePath: "/dev/null")),
                duration: CMTime(value: 10, timescale: 1),
                naturalSize: CGSize(width: 1920, height: 1080),
                preferredTransform: .identity,
                nominalFrameRate: 30
            ),
            driver: player
        )
    }

    // MARK: - Tests

    @Test("A fast drag shows one frame at a time and never falls behind")
    func latestFrame() async throws {
        model.beginScrubbing()
        model.updateScrubbing(to: 2)

        let first = try await driver.nextFrame()
        #expect(first.time == seconds(2))
        #expect(model.frameTime == .zero)

        for position in [3.0, 4, 5] {
            model.updateScrubbing(to: position)
        }
        #expect(model.currentTime == 5)
        first.finish()

        let second = try await driver.nextFrame()
        #expect(second.time == seconds(5))
        #expect(model.frameTime == seconds(2))

        second.finish()
        await waitForFrame(at: seconds(5))
        #expect(model.state == .scrubbing)
        #expect(driver.cancelCount == 0)
    }

    @Test("Lifting the finger lands on the exact time, even if an earlier frame arrives late")
    func exactEnd() async throws {
        model.beginScrubbing()
        model.updateScrubbing(to: 2)
        let frame = try await driver.nextFrame()
        frame.finish()
        await waitForFrame(at: seconds(2))

        model.updateScrubbing(to: 6)
        let late = try await driver.nextFrame()
        model.updateScrubbing(to: 8)
        model.endScrubbing()
        let seek = try await driver.nextSeek(for: model)
        late.finish()
        await Task.yield()

        #expect(model.state == .seeking)
        #expect(model.frameTime == seconds(2))

        await seek.finish()
        #expect(model.state == .paused)
        #expect(model.frameTime == seconds(8))
        #expect(model.currentTime == 8)
    }

    @Test("Grabbing the slider again during a seek keeps the choice to resume", arguments: [false, true])
    func grabDuringSeek(wasPlaying: Bool) async throws {
        if wasPlaying { model.togglePlayback() }
        model.beginScrubbing()
        model.updateScrubbing(to: 3)
        model.endScrubbing()
        let first = try await driver.nextSeek(for: model)

        #expect(model.state == .seeking)
        #expect(model.canScrub)
        #expect(!model.canTogglePlayback)

        model.beginScrubbing()
        #expect(model.state == .scrubbing)
        #expect(driver.cancelCount == 1)
        model.updateScrubbing(to: 7)
        model.endScrubbing()
        let second = try await driver.nextSeek(for: model)
        await first.finish()
        #expect(model.state == .seeking)

        await second.finish()
        let expected: VideoPlaybackViewModel.State = wasPlaying ? .playing : .paused
        #expect(model.state == expected)
        #expect(model.frameTime == seconds(7))
    }

    @Test("Leaving the app during a drag stops the preview frames")
    func pauseDuringDrag() async throws {
        model.togglePlayback()
        model.beginScrubbing()
        model.updateScrubbing(to: 4)
        let frame = try await driver.nextFrame()

        model.pause()
        #expect(model.state == .paused)
        #expect(driver.cancelCount == 1)

        model.updateScrubbing(to: 8)
        model.endScrubbing()
        frame.finish()
        await Task.yield()

        #expect(model.state == .paused)
        #expect(model.pendingSeek == nil)
        #expect(model.frameTime == .zero)
        #expect(driver.playCount == 1)
    }

    @Test("Edit returns to the tracked frame without starting playback")
    func showFrame() async throws {
        model.togglePlayback()
        driver.simulateCurrentTime(seconds(8))
        let edit = Task { await model.show(seconds(3)) }
        while model.pendingSeek == nil {
            await Task.yield()
        }

        let seek = try await driver.nextSeek(for: model)
        await seek.finish()
        let reached = await edit.value

        #expect(reached)
        #expect(model.state == .paused)
        #expect(model.frameTime == seconds(3))
        #expect(model.currentTime == 3)
        #expect(driver.playCount == 1)
    }

    @Test("An interrupted return never reports the tracked frame as visible", arguments: [false, true])
    func interruptedReturn(leavesApp: Bool) async throws {
        driver.simulateCurrentTime(seconds(8))
        let edit = Task { await model.show(seconds(3)) }
        while model.pendingSeek == nil {
            await Task.yield()
        }

        let seek = try await driver.nextSeek(for: model)
        if leavesApp { model.pause() }
        await seek.finish(false)
        let reached = await edit.value

        #expect(!reached)
        #expect(model.state == .paused)
        #expect(model.frameTime == seconds(8))
    }

    // MARK: - Private Methods

    private func waitForFrame(at time: CMTime) async {
        while model.frameTime != time {
            await Task.yield()
        }
    }

    private func seconds(_ value: Double) -> CMTime {
        CMTime(seconds: value, preferredTimescale: 600)
    }
}
