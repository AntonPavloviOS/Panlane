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
    private var progress = ProcessingProgress()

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

        return progress.update((time - start).seconds / duration)
    }
}
