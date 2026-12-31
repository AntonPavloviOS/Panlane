//
//  ControlledPlaybackDriver.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import AVFoundation
import CoreMedia
import Testing

@testable import Panlane

@MainActor
final class ControlledPlaybackDriver: PlaybackDriving {

    // MARK: - Nested Types

    typealias Reply = CheckedContinuation<Bool, Never>

    // MARK: - Properties

    let renderingPlayer = AVPlayer()

    let playbackStatus: AVPlayerItem.Status = .readyToPlay

    private(set) var timeControlStatus: AVPlayer.TimeControlStatus = .paused
    private(set) var playCount = 0
    private(set) var cancelCount = 0

    // MARK: - Private Properties

    private var position = CMTime.zero

    private let channel = AsyncStream<Reply>.makeStream()
    private let frames = AsyncStream<Frame>.makeStream()

    // MARK: - Playback

    func currentTime() -> CMTime {
        position
    }

    func simulateCurrentTime(_ time: CMTime) {
        position = time
    }

    func play() {
        playCount += 1
        timeControlStatus = .playing
    }

    func pause() {
        timeControlStatus = .paused
    }

    // MARK: - Seeking

    func cancelSeeking() {
        // Allow the test to deliver a late completion.
        cancelCount += 1
    }

    func seekPrecisely(to time: CMTime) async -> Bool {
        let finished: Bool = await withCheckedContinuation { reply in
            if case .terminated = channel.continuation.yield(reply) {
                reply.resume(returning: false)
            }
        }

        if finished && !Task.isCancelled {
            position = time
        }

        return finished
    }

    func nextSeek(
        for model: VideoPlaybackViewModel
    ) async throws -> Seek {
        let operation = try #require(model.pendingSeek)

        var iterator = channel.stream.makeAsyncIterator()

        let next = await iterator.next()
        let reply = try #require(next)

        return Seek(
            operation: operation,
            reply: reply
        )
    }

    // MARK: - Preview Frames

    func showFrame(near time: CMTime) async {
        let finished: Bool = await withCheckedContinuation { reply in
            if case .terminated = frames.continuation.yield(Frame(time: time, reply: reply)) {
                reply.resume(returning: false)
            }
        }

        if finished && !Task.isCancelled {
            position = time
        }
    }

    func nextFrame() async throws -> Frame {
        var iterator = frames.stream.makeAsyncIterator()

        let next = await iterator.next()

        return try #require(next)
    }

    // MARK: - Nested Types

    struct Frame: Sendable {

        // MARK: - Properties

        let time: CMTime
        let reply: Reply

        // MARK: - Methods

        func finish() {
            reply.resume(returning: true)
        }
    }

    // MARK: - Controlled Seek

    @MainActor
    final class Seek {

        // MARK: - Private Properties

        private let operation: VideoPlaybackViewModel.SeekOperation
        private var reply: Reply?

        // MARK: - Initialization

        init(
            operation: VideoPlaybackViewModel.SeekOperation,
            reply: Reply
        ) {
            self.operation = operation
            self.reply = reply
        }

        deinit {
            reply?.resume(returning: false)
        }

        // MARK: - Methods

        func finish(_ success: Bool = true) async {
            guard let reply else {
                Issue.record("Seek completed twice")
                return
            }

            self.reply = nil

            reply.resume(returning: success)

            await operation.wait()
        }
    }
}
