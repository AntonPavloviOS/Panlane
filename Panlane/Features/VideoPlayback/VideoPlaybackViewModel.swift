//
//  VideoPlaybackViewModel.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import AVFoundation
import CoreMedia
import Foundation
import Observation

@MainActor
@Observable
final class VideoPlaybackViewModel {

    // MARK: - State

    enum State: Equatable {
        case preparing
        case paused
        case waiting
        case playing
        case scrubbing
        case seeking
        case ended
        case failed
    }

    // MARK: - Properties

    let video: ImportedVideo

    // MARK: - Private Properties

    private let driver: any PlaybackDriving

    // MARK: - Computed Properties

    var player: AVPlayer {
        driver.renderingPlayer
    }

    // MARK: - Properties

    private(set) var state: State = .preparing
    private(set) var currentTime: TimeInterval = 0

    // MARK: - Computed Properties

    var duration: TimeInterval { video.duration.seconds }

    var showsPause: Bool {
        state == .playing || state == .waiting
    }

    var canTogglePlayback: Bool {
        state == .paused || state == .ended || showsPause
    }

    var canScrub: Bool {
        canTogglePlayback || state == .scrubbing
    }

    // MARK: - Private Properties

    @ObservationIgnored private var resumeAfterScrubbing = false
    @ObservationIgnored private var seekTask: Task<Void, Never>?
    @ObservationIgnored private var observation: PlaybackObservation?

    // MARK: - Initialization

    init(
        video: ImportedVideo,
        driver: any PlaybackDriving = AVPlayer()
    ) {
        self.video = video
        self.driver = driver

        synchronize()
    }

    // MARK: - Seek Operation

    nonisolated struct SeekOperation: Sendable {

        // MARK: - Private Properties

        fileprivate let task: Task<Void, Never>

        // MARK: - Methods

        func wait() async {
            await task.value
        }
    }

    // MARK: - Computed Properties

    var pendingSeek: SeekOperation? {
        seekTask.map { SeekOperation(task: $0) }
    }

    // MARK: - Playback

    func togglePlayback() {
        switch state {
        case .playing, .waiting:
            pause()

        case .paused:
            driver.play()
            synchronize()

        case .ended:
            seek(to: .zero, resume: true)

        case .preparing, .scrubbing, .seeking, .failed:
            break
        }
    }

    func pause() {
        resumeAfterScrubbing = false
        cancelSeek()
        driver.pause()

        guard state != .ended,
              state != .failed,
              state != .preparing else {
            return
        }

        let isAtEnd = updateCurrentTime()

        state = isAtEnd ? .ended : .paused
    }

    func pauseAndGetCurrentTime() -> CMTime? {
        guard state == .playing || state == .paused else {
            return nil
        }

        if state == .playing {
            pause()
        }

        let time = driver.currentTime()

        guard state == .paused,
              time.isNumeric,
              time >= .zero,
              time < video.duration else {
            return nil
        }

        return time
    }

    // MARK: - Timeline

    func beginScrubbing() {
        guard canTogglePlayback else { return }

        resumeAfterScrubbing = showsPause
        state = .scrubbing
        driver.pause()
    }

    func updateScrubbing(to seconds: TimeInterval) {
        guard state == .scrubbing,
              seconds.isFinite else {
            return
        }

        currentTime = min(max(seconds, 0), duration)
    }

    func endScrubbing() {
        guard state == .scrubbing else { return }

        let target = currentTime >= duration
            ? video.duration
            : CMTime(
                seconds: currentTime,
                preferredTimescale: max(video.duration.timescale, 600)
            )

        seek(
            to: min(target, video.duration),
            resume: resumeAfterScrubbing
        )
    }

    // MARK: - Private Methods

    private func seek(to target: CMTime, resume: Bool) {
        state = .seeking

        seekTask = Task { [weak self, driver] in
            guard !Task.isCancelled else { return }

            let finished = await driver.seekPrecisely(to: target)

            guard !Task.isCancelled,
                  let self,
                  self.state == .seeking else {
                return
            }

            self.seekTask = nil

            if finished, target >= self.video.duration {
                self.finishPlayback()
                return
            }

            self.state = .paused

            if finished, resume {
                driver.play()
            }

            self.synchronize()
        }
    }

    private func cancelSeek() {
        guard let seekTask else { return }

        seekTask.cancel()
        self.seekTask = nil

        driver.cancelSeeking()
    }

    // MARK: - Observation

    // Run from the playback screen's .task so cancellation removes all observers.
    func observePlayback() async {
        guard !Task.isCancelled, state != .failed else { return }

        let item = player.currentItem ?? AVPlayerItem(url: video.url)
        if let observation {
            observation.stop()
            pause()
        }
        let session = PlaybackObservation(player: player, item: item)
        observation = session

        defer {
            session.stop()
            if observation === session {
                observation = nil
                pause()
            }
        }

        if player.currentItem == nil {
            player.replaceCurrentItem(with: item)
        }
        synchronize()
        guard state != .failed else { return }

        for await event in session.events {
            guard !Task.isCancelled, observation === session else { break }
            handlePlaybackEvent(event)
            if state == .failed { break }
        }
    }

    // MARK: - Private Methods

    private func handlePlaybackEvent(
        _ event: PlaybackObservation.Event
    ) {
        switch event {
        case .changed:
            synchronize()

        case .tick:
            if state == .playing {
                updateCurrentTime()
            }

        case .ended:
            if canTogglePlayback, state != .ended {
                finishPlayback()
            }

        case .failed:
            fail()
        }
    }

    private func synchronize() {
        guard state != .failed else { return }

        let status = driver.playbackStatus

        if status == .failed {
            fail()
            return
        }

        guard status == .readyToPlay,
              state != .scrubbing,
              state != .seeking,
              state != .ended else {
            return
        }

        let isAtEnd = updateCurrentTime()

        switch driver.timeControlStatus {
        case .paused:
            state = isAtEnd ? .ended : .paused

        case .playing:
            state = .playing

        case .waitingToPlayAtSpecifiedRate:
            state = .waiting

        @unknown default:
            state = .paused
        }
    }

    /// Returns whether the player has reached the end of the video.
    @discardableResult
    private func updateCurrentTime() -> Bool {
        let time = driver.currentTime()

        guard time.isNumeric else { return false }

        currentTime = min(max(time.seconds, 0), duration)

        return time >= video.duration
    }

    private func finishPlayback() {
        driver.pause()
        currentTime = duration
        state = .ended
    }

    private func fail() {
        cancelSeek()
        driver.pause()
        state = .failed
    }
}

// MARK: - AVFoundation events

@MainActor
private final class PlaybackObservation {

    // MARK: - Nested Types

    nonisolated enum Event: Sendable {
        case changed, tick, ended, failed
    }

    // MARK: - Properties

    let events: AsyncStream<Event>

    // MARK: - Private Properties

    private var teardown: (() -> Void)?

    // MARK: - Initialization

    init(player: AVPlayer, item: AVPlayerItem) {
        let (stream, sink) = AsyncStream<Event>.makeStream()
        events = stream

        let itemStatus = item.observe(\.status) { @Sendable _, _ in
            sink.yield(.changed)
        }
        let playerStatus = player.observe(\.status) { @Sendable _, _ in
            sink.yield(.changed)
        }
        let controlStatus = player.observe(\.timeControlStatus) { @Sendable _, _ in
            sink.yield(.changed)
        }
        let timeToken = player.addPeriodicTimeObserver(
            forInterval: CMTime(value: 1, timescale: 10),
            queue: .main
        ) { _ in
            sink.yield(.tick)
        }

        let center = NotificationCenter.default
        let endToken = center.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification,
            object: item,
            queue: nil
        ) { @Sendable _ in
            sink.yield(.ended)
        }
        let failureToken = center.addObserver(
            forName: AVPlayerItem.failedToPlayToEndTimeNotification,
            object: item,
            queue: nil
        ) { @Sendable _ in
            sink.yield(.failed)
        }

        teardown = {
            sink.finish()
            itemStatus.invalidate()
            playerStatus.invalidate()
            controlStatus.invalidate()
            player.removeTimeObserver(timeToken)
            center.removeObserver(endToken)
            center.removeObserver(failureToken)
        }
    }

    // MARK: - Methods

    func stop() {
        teardown?()
        teardown = nil
    }
}
