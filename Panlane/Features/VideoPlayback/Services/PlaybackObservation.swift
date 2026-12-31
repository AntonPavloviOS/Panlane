//
//  PlaybackObservation.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import AVFoundation
import CoreMedia
import Foundation

@MainActor
final class PlaybackObservation {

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
