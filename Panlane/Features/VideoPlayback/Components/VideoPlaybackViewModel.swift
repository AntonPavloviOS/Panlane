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

    // Keep the temporary file alive for the entire playback session.
    let video: ImportedVideo
    let player = AVPlayer()

    private(set) var state: State = .preparing
    private(set) var currentTime: TimeInterval = 0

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

    @ObservationIgnored private var resumeAfterScrubbing = false
    @ObservationIgnored private var seekTask: Task<Void, Never>?
    @ObservationIgnored private var observation: PlaybackObservation?

    init(video: ImportedVideo) {
        self.video = video
    }

    // MARK: - Playback

    func togglePlayback() {
        switch state {
        case .playing, .waiting:
            pause()
        case .paused:
            player.play()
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
        player.pause()

        guard state != .ended, state != .failed, state != .preparing else {
            return
        }

        state = .paused
        updateCurrentTime()
    }

    // MARK: - Timeline

    func beginScrubbing() {
        guard canTogglePlayback else { return }
        resumeAfterScrubbing = showsPause
        state = .scrubbing
        player.pause()
    }

    func updateScrubbing(to seconds: TimeInterval) {
        guard state == .scrubbing, seconds.isFinite else { return }
        currentTime = min(max(seconds, 0), duration)
    }

    func endScrubbing() {
        guard state == .scrubbing else { return }
        let target = currentTime >= duration
            ? video.duration
            : CMTime(seconds: currentTime, preferredTimescale: max(video.duration.timescale, 600))
        seek(to: min(target, video.duration), resume: resumeAfterScrubbing)
    }

    private func seek(to target: CMTime, resume: Bool) {
        state = .seeking
        seekTask = Task { [weak self, player] in
            guard !Task.isCancelled else { return }
            let finished = await player.seek(
                to: target,
                toleranceBefore: .zero,
                toleranceAfter: .zero
            )

            guard !Task.isCancelled, let self, self.state == .seeking else {
                return
            }

            self.seekTask = nil
            if finished, target >= self.video.duration {
                self.finishPlayback()
                return
            }

            self.state = .paused
            if finished, resume {
                player.play()
            }
            self.synchronize()
        }
    }

    private func cancelSeek() {
        guard let seekTask else { return }
        seekTask.cancel()
        self.seekTask = nil
        player.currentItem?.cancelPendingSeeks()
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
            if state == .failed { break }
        }
    }

    private func synchronize() {
        guard let item = player.currentItem, state != .failed else { return }
        if player.status == .failed || item.status == .failed {
            fail()
            return
        }

        guard item.status == .readyToPlay,
              state != .scrubbing, state != .seeking, state != .ended else {
            return
        }

        updateCurrentTime()
        switch player.timeControlStatus {
        case .paused: state = .paused
        case .playing: state = .playing
        case .waitingToPlayAtSpecifiedRate: state = .waiting
        @unknown default: state = .paused
        }
    }

    private func updateCurrentTime() {
        let seconds = player.currentTime().seconds
        guard seconds.isFinite else { return }
        currentTime = min(max(seconds, 0), duration)
    }

    private func finishPlayback() {
        player.pause()
        currentTime = duration
        state = .ended
    }

    private func fail() {
        cancelSeek()
        player.pause()
        state = .failed
    }
}

// MARK: - AVFoundation events

@MainActor
private final class PlaybackObservation {
    nonisolated enum Event: Sendable {
        case changed, tick, ended, failed
    }

    let events: AsyncStream<Event>
    private var teardown: (() -> Void)?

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

    func stop() {
        teardown?()
        teardown = nil
    }
}
