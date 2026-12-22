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
    var renderingPlayer: AVPlayer { get }
    var playbackStatus: AVPlayerItem.Status { get }
    var timeControlStatus: AVPlayer.TimeControlStatus { get }

    func currentTime() -> CMTime
    func play()
    func pause()
    func seekPrecisely(to time: CMTime) async -> Bool
    func cancelSeeking()
}

// MARK: - AVPlayer

extension AVPlayer: PlaybackDriving {
    var renderingPlayer: AVPlayer {
        self
    }

    var playbackStatus: AVPlayerItem.Status {
        if status == .failed {
            return .failed
        }

        return currentItem?.status ?? .unknown
    }

    func seekPrecisely(to time: CMTime) async -> Bool {
        await seek(
            to: time,
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
    }

    func cancelSeeking() {
        currentItem?.cancelPendingSeeks()
    }
}
