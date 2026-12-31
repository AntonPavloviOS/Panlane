//
//  PlayableTrack.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import AVFoundation

nonisolated extension [AVAssetTrack] {
    func firstPlayable() async throws -> AVAssetTrack? {
        for track in self {
            let (isEnabled, isPlayable) = try await track.load(.isEnabled, .isPlayable)
            try Task.checkCancellation()

            if isEnabled && isPlayable {
                return track
            }
        }

        return nil
    }
}
