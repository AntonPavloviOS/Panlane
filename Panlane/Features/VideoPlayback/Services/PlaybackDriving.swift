//
//  PlaybackDriving.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import AVFoundation
import CoreMedia

@MainActor
protocol PlaybackDriving: AnyObject {

    // MARK: - Computed Properties

    var renderingPlayer: AVPlayer { get }
    var playbackStatus: AVPlayerItem.Status { get }
    var timeControlStatus: AVPlayer.TimeControlStatus { get }

    // MARK: - Methods

    func currentTime() -> CMTime
    func play()
    func pause()
    func seekPrecisely(to time: CMTime) async -> Bool
    func showFrame(near time: CMTime) async
    func cancelSeeking()
}

// MARK: - AVPlayer

extension AVPlayer: PlaybackDriving {

    // MARK: - Computed Properties

    var renderingPlayer: AVPlayer {
        self
    }

    var playbackStatus: AVPlayerItem.Status {
        if status == .failed {
            return .failed
        }

        return currentItem?.status ?? .unknown
    }

    // MARK: - Methods

    func seekPrecisely(to time: CMTime) async -> Bool {
        await seek(
            to: time,
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
    }

    func showFrame(near time: CMTime) async {
        let tolerance = CMTime(value: 1, timescale: 10)
        _ = await seek(
            to: time,
            toleranceBefore: tolerance,
            toleranceAfter: tolerance
        )
    }

    func cancelSeeking() {
        currentItem?.cancelPendingSeeks()
    }
}
