//
//  TrackingProgressLimiterTests.swift
//  Panlane
//
//  Created by Anton on 12/30/26.
//

import CoreMedia
import Testing

@testable import Panlane

@Suite("Tracking progress")
struct TrackingProgressLimiterTests {

    // MARK: - Private Properties

    private let origin = ContinuousClock.now
    private let range = CMTimeRange(
        start: CMTime(value: 2, timescale: 1),
        duration: CMTime(value: 4, timescale: 1)
    )

    // MARK: - Tests

    @Test("Publishes at most once every 200 ms, relative to the selected frame")
    func throttling() {
        var limiter = TrackingProgressLimiter(range: range, now: origin)
        let early = limiter.update(at: time(3), now: instant(199))
        let first = limiter.update(at: time(3), now: instant(200))
        let skipped = limiter.update(at: time(4), now: instant(399))
        let second = limiter.update(at: time(4), now: instant(400))
        #expect(early == nil)
        #expect(first == 0.25)
        #expect(skipped == nil)
        #expect(second == 0.5)
    }

    @Test("Repeated percentages and backwards timestamps are ignored")
    func monotonicity() {
        var limiter = TrackingProgressLimiter(range: range, now: origin)
        let first = limiter.update(at: time(4), now: instant(200))
        let repeatTime = CMTime(value: 401, timescale: 100)
        let duplicate = limiter.update(at: repeatTime, now: instant(400))
        let backwards = limiter.update(at: time(3), now: instant(600))
        let end = limiter.update(at: range.end, now: instant(800))
        #expect(first == 0.5)
        #expect(duplicate == nil)
        #expect(backwards == nil)
        #expect(end == 0.99)
    }

    @Test("Invalid time and empty ranges never produce progress")
    func invalidInput() {
        var limiter = TrackingProgressLimiter(range: range, now: origin)
        var empty = TrackingProgressLimiter(range: .zero, now: origin)
        let invalid = limiter.update(at: .invalid, now: instant(200))
        let zeroDuration = empty.update(at: time(1), now: instant(200))
        #expect(invalid == nil)
        #expect(zeroDuration == nil)
    }

    @Test("A longer audio track does not dilute video progress")
    func videoEnd() throws {
        let requested = CMTimeRange(start: time(2), duration: time(8))
        let video = CMTimeRange(start: .zero, duration: time(6))
        let actual = try VideoFrameReader.readingRange(requested: requested, track: video)
        var limiter = TrackingProgressLimiter(range: actual, now: origin)
        let midpoint = limiter.update(at: time(4), now: instant(200))
        #expect(midpoint == 0.5)
    }

    // MARK: - Private Methods

    private func time(_ seconds: Int64) -> CMTime {
        CMTime(value: seconds, timescale: 1)
    }

    private func instant(_ milliseconds: Int) -> ContinuousClock.Instant {
        origin.advanced(by: .milliseconds(milliseconds))
    }
}
