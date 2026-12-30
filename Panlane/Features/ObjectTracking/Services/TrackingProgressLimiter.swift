//
//  TrackingProgressLimiter.swift
//  Panlane
//
//  Created by Anton on 12/30/26.
//

import CoreMedia

/// One reader pass. Media time measures work, wall time limits UI updates.
nonisolated struct TrackingProgressLimiter {

    // MARK: - Private Properties

    private let start: CMTime
    private let duration: Double
    private var nextCheck: ContinuousClock.Instant
    private var lastPercent = 0

    // MARK: - Initialization

    init(range: CMTimeRange, now: ContinuousClock.Instant = ContinuousClock.now) {
        start = range.start
        duration = range.duration.seconds
        nextCheck = now.advanced(by: .milliseconds(200))
    }

    // MARK: - Methods

    mutating func update(at time: CMTime, now: ContinuousClock.Instant = ContinuousClock.now) -> Double? {
        guard now >= nextCheck, duration.isFinite, duration > 0 else { return nil }
        nextCheck = now.advanced(by: .milliseconds(200))

        let fraction = (time - start).seconds / duration
        guard fraction.isFinite, fraction > 0 else { return nil }

        // Only a finished timeline confirms completion.
        let percent = min(99, Int(min(1, fraction) * 100))
        guard percent > lastPercent else { return nil }
        lastPercent = percent
        return Double(percent) / 100
    }
}
