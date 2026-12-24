//
//  TrackingTimeline.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia

nonisolated struct TrackingTimeline: Equatable, Sendable {

    let track: SubjectTrack
    let end: CMTime

    var start: CMTime {
        track.selection.frameTime
    }

    // The end is exclusive, including when tracking stops after a loss.
    func rect(at time: CMTime) -> CGRect? {
        guard time.isNumeric, end.isNumeric,
              time >= start, time < end else {
            return nil
        }

        let samples = track.samples
        var low = 0
        var high = samples.count

        // Find the first observation strictly after the requested time.
        while low < high {
            let middle = low + (high - low) / 2

            if samples[middle].frameTime <= time {
                low = middle + 1
            } else {
                high = middle
            }
        }

        guard low > 0 else {
            return track.selection.normalizedRect
        }

        return samples[low - 1].normalizedRect
    }
}
