//
//  VideoPlaybackViewModelTests.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import AVFoundation
import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

@MainActor
@Suite("Video Playback ViewModel", .timeLimit(.minutes(1)))
struct VideoPlaybackViewModelTests {

    // MARK: - Initial State

    @Test("Initial state is preparing")
    func initialStateIsPreparing() {
        let viewModel = makeViewModel()

        #expect(viewModel.state == .preparing)
        #expect(viewModel.currentTime == 0)
        #expect(!viewModel.showsPause)
        #expect(!viewModel.canTogglePlayback)
        #expect(!viewModel.canScrub)
        #expect(viewModel.player.currentItem == nil)
    }

    @Test("Video duration preserves fractional seconds")
    func preservesFractionalDuration() {
        let viewModel = makeViewModel()

        #expect(abs(viewModel.duration - 9.435) < 0.000001)
    }

    // MARK: - Playback

    @Test("Playback commands are ignored while preparing")
    func ignoresPlaybackWhilePreparing() {
        let viewModel = makeViewModel()

        viewModel.togglePlayback()
        viewModel.pause()

        #expect(viewModel.state == .preparing)
        #expect(viewModel.currentTime == 0)
        #expect(viewModel.player.rate == 0)
    }

    // MARK: - Scrubbing

    @Test("Scrubbing is unavailable while preparing")
    func ignoresScrubbingWhilePreparing() {
        let viewModel = makeViewModel()

        viewModel.beginScrubbing()
        viewModel.updateScrubbing(to: 5)
        viewModel.endScrubbing()

        #expect(viewModel.state == .preparing)
        #expect(viewModel.currentTime == 0)
        #expect(!viewModel.canScrub)
    }

    // MARK: - Cancellation

    @Test("Cancelled observation does not prepare a player item")
    func cancellationBeforeObservation() async {
        let viewModel = makeViewModel()

        let task = Task { @MainActor in
            await viewModel.observePlayback()
        }

        task.cancel()

        await task.value

        #expect(viewModel.player.currentItem == nil)
        #expect(viewModel.state == .preparing)
        #expect(viewModel.currentTime == 0)
    }

    // MARK: - Failure

    @Test("Missing video transitions playback to failed state")
    func missingVideoFailsPlayback() async {
        let viewModel = makeViewModel()

        await viewModel.observePlayback()

        #expect(viewModel.state == .failed)
        #expect(!viewModel.canTogglePlayback)
        #expect(!viewModel.canScrub)
        #expect(!viewModel.showsPause)
        #expect(viewModel.player.rate == 0)
    }

    // MARK: - Audio

    @Test("The audio session is ready before playback and released after it")
    func audioSession() async {
        let audio = AudioSessionRecorder()
        let viewModel = makeViewModel(audio: audio)

        await viewModel.observePlayback()

        let calls = await audio.history.calls
        #expect(calls == ["prepare", "release"])
    }

    // MARK: - Helpers

    private func makeViewModel(
        driver: any PlaybackDriving = AVPlayer(),
        audio: any PlaybackAudioManaging = AudioSessionRecorder()
    ) -> VideoPlaybackViewModel {
        let video = ImportedVideo(
            source: .sample(
                FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString)
                    .appendingPathExtension("mov")
            ),
            duration: CMTime(
                value: 9435,
                timescale: 1000
            ),
            naturalSize: CGSize(
                width: 3840,
                height: 2160
            ),
            preferredTransform: .identity,
            nominalFrameRate: 60
        )

        return VideoPlaybackViewModel(
            video: video,
            driver: driver,
            audio: audio
        )
    }
}

private nonisolated struct AudioSessionRecorder: PlaybackAudioManaging {

    // MARK: - Properties

    let history = AudioSessionHistory()

    // MARK: - Methods

    @concurrent
    func prepare(for source: ImportedVideo.Source) async {
        await history.record("prepare")
    }

    @concurrent
    func release() async {
        await history.record("release")
    }
}

private actor AudioSessionHistory {

    // MARK: - Properties

    private(set) var calls: [String] = []

    // MARK: - Methods

    func record(_ call: String) {
        calls.append(call)
    }
}

// MARK: - Controlled Playback

@MainActor
extension VideoPlaybackViewModelTests {

    @Test("Play and pause update the controls")
    func playAndPause() {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        #expect(model.state == .paused)
        #expect(model.canScrub)
        #expect(model.canTogglePlayback)

        model.togglePlayback()

        #expect(model.state == .playing)
        #expect(model.showsPause)
        #expect(driver.playCount == 1)

        model.togglePlayback()

        #expect(model.state == .paused)
        #expect(!model.showsPause)
        #expect(driver.playCount == 1)
    }

    // MARK: - Scrubbing

    @Test(
        "Seeking restores the previous playback state",
        arguments: [false, true]
    )
    func seekRestoresState(
        wasPlaying: Bool
    ) async throws {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        if wasPlaying {
            model.togglePlayback()
        }

        model.beginScrubbing()
        model.updateScrubbing(to: 3.5)

        #expect(model.state == .scrubbing)
        #expect(driver.timeControlStatus == .paused)
        #expect(model.currentTime == 3.5)
        #expect(driver.currentTime() == .zero)

        model.endScrubbing()

        let seek = try await driver.nextSeek(for: model)

        #expect(model.state == .seeking)
        #expect(!model.canTogglePlayback)

        await seek.finish()

        let expected: VideoPlaybackViewModel.State =
            wasPlaying ? .playing : .paused

        #expect(model.state == expected)
        #expect(model.currentTime == 3.5)
    }

    @Test("Scrubbing clamps time and ignores invalid input")
    func scrubbingBounds() {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        model.beginScrubbing()

        model.updateScrubbing(to: 2)
        model.updateScrubbing(to: .nan)

        #expect(model.currentTime == 2)

        model.updateScrubbing(to: .infinity)

        #expect(model.currentTime == 2)

        model.updateScrubbing(to: -5)

        #expect(model.currentTime == 0)

        model.updateScrubbing(to: model.duration + 10)

        #expect(model.currentTime == model.duration)
    }

    // MARK: - Replay

    @Test("Replay starts at zero after seeking to the end")
    func replayFromEnd() async throws {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        model.beginScrubbing()
        model.updateScrubbing(to: model.duration)
        model.endScrubbing()

        let end = try await driver.nextSeek(for: model)

        await end.finish()

        #expect(model.state == .ended)
        #expect(model.currentTime == model.duration)
        #expect(model.canTogglePlayback)

        model.togglePlayback()

        let replay = try await driver.nextSeek(for: model)

        await replay.finish()

        #expect(model.state == .playing)
        #expect(model.currentTime == 0)
    }

    @Test(
        "Interrupted replay remains available at the end of the video",
        arguments: [false, true]
    )
    func interruptedReplay(
        pauseDuringSeek: Bool
    ) async throws {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        model.beginScrubbing()
        model.updateScrubbing(to: model.duration)
        model.endScrubbing()

        let end = try await driver.nextSeek(for: model)

        await end.finish()

        try #require(model.state == .ended)

        model.togglePlayback()

        let replay = try await driver.nextSeek(for: model)

        if pauseDuringSeek {
            model.pause()
        }

        await replay.finish(false)

        #expect(model.state == .ended)
        #expect(model.currentTime == model.duration)
        #expect(model.pendingSeek == nil)
        #expect(driver.playCount == 0)

        model.togglePlayback()

        let retry = try await driver.nextSeek(for: model)

        await retry.finish()

        #expect(model.state == .playing)
        #expect(model.currentTime == 0)
        #expect(driver.playCount == 1)
    }

    // MARK: - Interrupted Seek

    @Test("An interrupted seek does not resume playback")
    func interruptedSeek() async throws {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        model.togglePlayback()

        model.beginScrubbing()
        model.updateScrubbing(to: 4)
        model.endScrubbing()

        let seek = try await driver.nextSeek(for: model)

        await seek.finish(false)

        #expect(model.state == .paused)
        #expect(model.currentTime == 0)
        #expect(driver.playCount == 1)
    }

    // MARK: - Concurrent Seeks

    @Test("A cancelled seek cannot overwrite a newer seek")
    func lateSeekCompletion() async throws {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        model.togglePlayback()

        model.beginScrubbing()
        model.updateScrubbing(to: 2)
        model.endScrubbing()

        let first = try await driver.nextSeek(for: model)

        model.pause()

        #expect(driver.cancelCount == 1)
        #expect(model.state == .paused)
        #expect(model.pendingSeek == nil)

        model.beginScrubbing()
        model.updateScrubbing(to: 7)
        model.endScrubbing()

        let second = try await driver.nextSeek(for: model)

        await first.finish()

        #expect(model.state == .seeking)
        #expect(model.currentTime == 7)
        #expect(driver.playCount == 1)

        await second.finish()

        #expect(model.state == .paused)
        #expect(model.currentTime == 7)
        #expect(driver.playCount == 1)
    }
}

// MARK: - Subject Selection

@MainActor
extension VideoPlaybackViewModelTests {

    @Test("Subject selection is unavailable while preparing")
    func ignoresSelectionWhilePreparing() {
        let model = makeViewModel()

        let time = model.pauseAndGetCurrentTime()

        #expect(time == nil)
        #expect(model.state == .preparing)
    }

    @Test("The first video frame can be selected")
    func selectsFirstVideoFrame() throws {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        let time = try #require(
            model.pauseAndGetCurrentTime()
        )

        #expect(time == .zero)
        #expect(model.state == .paused)
    }

    @Test(
        "Subject selection captures the exact playback time",
        arguments: [false, true]
    )
    func capturesExactSelectionTime(
        wasPlaying: Bool
    ) throws {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        if wasPlaying {
            model.togglePlayback()
        }

        let expectedTime = CMTime(
            value: 1001,
            timescale: 30000
        )

        driver.simulateCurrentTime(expectedTime)

        let selectedTime = try #require(
            model.pauseAndGetCurrentTime()
        )

        #expect(selectedTime == expectedTime)
        #expect(model.state == .paused)
        #expect(driver.timeControlStatus == .paused)
    }

    @Test(
        "Subject selection rejects invalid playback times",
        arguments: [
            CMTime.invalid,
            CMTime.indefinite,
            CMTime.positiveInfinity,
            CMTime.negativeInfinity,
            CMTime(value: -1, timescale: 600),
        ]
    )
    func rejectsInvalidSelectionTime(
        time: CMTime
    ) {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        driver.simulateCurrentTime(time)

        let selectedTime = model.pauseAndGetCurrentTime()

        #expect(selectedTime == nil)
    }

    @Test("Subject selection rejects the video duration")
    func rejectsSelectionAtVideoDuration() {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        driver.simulateCurrentTime(model.video.duration)

        let time = model.pauseAndGetCurrentTime()

        #expect(time == nil)
    }

    @Test("Subject selection rejects time beyond video duration")
    func rejectsSelectionBeyondVideoDuration() {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        let time = CMTimeAdd(
            model.video.duration,
            CMTime(value: 1, timescale: 600)
        )

        driver.simulateCurrentTime(time)

        let selectedTime = model.pauseAndGetCurrentTime()

        #expect(selectedTime == nil)
    }

    @Test("Subject selection does not interrupt seeking")
    func ignoresSelectionDuringSeeking() async throws {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        model.beginScrubbing()
        model.updateScrubbing(to: 3.5)

        let scrubbingTime = model.pauseAndGetCurrentTime()

        #expect(scrubbingTime == nil)
        #expect(model.state == .scrubbing)

        model.endScrubbing()

        let seek = try await driver.nextSeek(for: model)

        let seekingTime = model.pauseAndGetCurrentTime()

        #expect(seekingTime == nil)
        #expect(model.state == .seeking)
        #expect(driver.cancelCount == 0)

        await seek.finish()

        let selectedTime = try #require(
            model.pauseAndGetCurrentTime()
        )

        #expect(selectedTime == CMTime(value: 7, timescale: 2))
        #expect(model.state == .paused)
    }

    @Test("Subject selection is unavailable after playback ends")
    func ignoresSelectionAfterPlaybackEnds() async throws {
        let driver = ControlledPlaybackDriver()
        let model = makeViewModel(driver: driver)

        model.beginScrubbing()
        model.updateScrubbing(to: model.duration)
        model.endScrubbing()

        let seek = try await driver.nextSeek(for: model)

        await seek.finish()

        #expect(model.state == .ended)

        let time = model.pauseAndGetCurrentTime()

        #expect(time == nil)
        #expect(model.state == .ended)
    }
}
