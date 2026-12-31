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

    private(set) var state: State = .preparing
    private(set) var currentTime: TimeInterval = 0

    // MARK: - Private Properties

    private var scrubbedTime: CMTime?

    private let driver: any PlaybackDriving
    private let audio: any PlaybackAudioManaging
    private let follower: FrameFollower

    @ObservationIgnored private var resumeAfterScrubbing = false
    @ObservationIgnored private var seekTask: Task<Bool, Never>?
    @ObservationIgnored private var observation: PlaybackObservation?

    // MARK: - Computed Properties

    var player: AVPlayer {
        driver.renderingPlayer
    }

    var duration: TimeInterval { video.duration.seconds }

    var frameTime: CMTime {
        scrubbedTime ?? driver.currentTime()
    }

    var showsPause: Bool {
        state == .playing || state == .waiting
    }

    var canTogglePlayback: Bool {
        state == .paused || state == .ended || showsPause
    }

    var canScrub: Bool {
        canTogglePlayback || state == .scrubbing || state == .seeking
    }

    // MARK: - Initialization

    init(
        video: ImportedVideo,
        driver: any PlaybackDriving = AVPlayer(),
        audio: any PlaybackAudioManaging = PlaybackAudioSession()
    ) {
        self.video = video
        self.driver = driver
        self.audio = audio
        follower = FrameFollower(driver: driver)

        synchronize()
    }

    // MARK: - Seek Operation

    nonisolated struct SeekOperation: Sendable {

        // MARK: - Private Properties

        fileprivate let task: Task<Bool, Never>

        // MARK: - Methods

        func wait() async {
            _ = await task.value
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
        scrubbedTime = nil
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

    func show(_ time: CMTime) async -> Bool {
        pause()
        guard state == .paused || state == .ended else { return false }

        let reached = await seek(to: time, resume: false).value
        return reached && state == .paused
    }

    // MARK: - Timeline

    func beginScrubbing() {
        guard canTogglePlayback || state == .seeking else { return }

        if state != .seeking {
            resumeAfterScrubbing = showsPause
        }

        cancelSeek()
        state = .scrubbing
        driver.pause()
    }

    func updateScrubbing(to seconds: TimeInterval) {
        guard state == .scrubbing,
              seconds.isFinite else {
            return
        }

        currentTime = min(max(seconds, 0), duration)

        follower.follow(mediaTime(at: currentTime)) { [weak self] time in
            self?.scrubbedTime = time
        }
    }

    func endScrubbing() {
        guard state == .scrubbing else { return }

        follower.stop()
        seek(
            to: mediaTime(at: currentTime),
            resume: resumeAfterScrubbing
        )
    }

    // MARK: - Private Methods

    private func mediaTime(at seconds: TimeInterval) -> CMTime {
        guard seconds < duration else { return video.duration }

        let time = CMTime(
            seconds: seconds,
            preferredTimescale: max(video.duration.timescale, 600)
        )

        return min(time, video.duration)
    }

    @discardableResult
    private func seek(to target: CMTime, resume: Bool) -> Task<Bool, Never> {
        resumeAfterScrubbing = resume
        state = .seeking

        let task = Task { [weak self, driver] in
            guard !Task.isCancelled else { return false }

            let finished = await driver.seekPrecisely(to: target)

            guard !Task.isCancelled,
                  let self,
                  self.state == .seeking else {
                return false
            }

            self.seekTask = nil
            self.scrubbedTime = nil

            if finished, target >= self.video.duration {
                self.finishPlayback()
                return true
            }

            self.state = .paused

            if finished, resume {
                driver.play()
            }

            self.synchronize()
            return finished
        }

        seekTask = task
        return task
    }

    private func cancelSeek() {
        let wasFollowing = follower.stop()
        guard seekTask != nil || wasFollowing else { return }

        seekTask?.cancel()
        seekTask = nil

        driver.cancelSeeking()
    }
}

// MARK: - Observation

extension VideoPlaybackViewModel {

    // MARK: - Methods

    // Run from the playback screen's .task so cancellation removes all observers.
    func observePlayback() async {
        guard !Task.isCancelled, state != .failed else { return }

        await audio.prepare(for: video.source)
        await observeEvents()
        await audio.release()
    }

    // MARK: - Private Methods

    private func observeEvents() async {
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
        scrubbedTime = nil
        driver.pause()
        state = .failed
    }
}
