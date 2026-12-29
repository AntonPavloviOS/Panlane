//
//  TrackingTimelineTests.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Tracking timeline")
struct TrackingTimelineTests {

    // MARK: - Private Properties

    private let initial = CGRect(
        x: 0.1,
        y: 0.2,
        width: 0.2,
        height: 0.2
    )

    private let first = CGRect(
        x: 0.2,
        y: 0.2,
        width: 0.2,
        height: 0.2
    )

    private let second = CGRect(
        x: 0.4,
        y: 0.2,
        width: 0.2,
        height: 0.2
    )

    // MARK: - Initial Selection

    @Test("Shows the selection until the first observation")
    func initialSelection() throws {
        let timeline = try makeTimeline()

        #expect(timeline.rect(at: ms(999)) == nil)
        #expect(timeline.rect(at: ms(1000)) == initial)
        #expect(timeline.rect(at: ms(1039)) == initial)
        #expect(timeline.rect(at: ms(1040)) == first)
    }

    // MARK: - Seeking

    @Test("Holds the previous box across gaps and handles backward seeks")
    func seeking() throws {
        let timeline = try makeTimeline()

        #expect(timeline.rect(at: ms(1250)) == second)
        #expect(timeline.rect(at: ms(1199)) == first)
        #expect(timeline.rect(at: ms(1200)) == second)
        #expect(timeline.rect(at: ms(1080)) == first)
    }

    // MARK: - Tracking Loss and Replay

    @Test("Hides the box at the cutoff and restores it on replay")
    func cutoffAndReplay() throws {
        let timeline = try makeTimeline()

        #expect(timeline.rect(at: ms(1319)) == second)
        #expect(timeline.rect(at: ms(1320)) == nil)
        #expect(timeline.rect(at: ms(1400)) == nil)
        #expect(timeline.rect(at: .zero) == nil)
        #expect(timeline.rect(at: ms(1040)) == first)
    }

    // MARK: - Invalid Times

    @Test("Rejects nonnumeric times and an empty interval")
    func invalidTimes() throws {
        let timeline = try makeTimeline()

        #expect(timeline.rect(at: .invalid) == nil)
        #expect(timeline.rect(at: .indefinite) == nil)

        let empty = TrackingTimeline(
            track: timeline.track,
            end: timeline.start
        )

        let invalid = TrackingTimeline(
            track: timeline.track,
            end: .invalid
        )

        #expect(empty.rect(at: timeline.start) == nil)
        #expect(invalid.rect(at: timeline.start) == nil)
    }

    // MARK: - Helpers

    private func makeTimeline() throws -> TrackingTimeline {
        let selection = try #require(
            SubjectSelection(
                normalizedRect: initial,
                frameTime: CMTime(value: 25, timescale: 25)
            )
        )

        let firstSample = try #require(
            TrackingSample(
                frameTime: CMTime(value: 26, timescale: 25),
                normalizedRect: first,
                confidence: 0.9
            )
        )

        let secondSample = try #require(
            TrackingSample(
                frameTime: CMTime(value: 30, timescale: 25),
                normalizedRect: second,
                confidence: 0.9
            )
        )

        let track = try #require(
            SubjectTrack(
                selection: selection,
                samples: [firstSample, secondSample]
            )
        )

        return TrackingTimeline(
            track: track,
            end: ms(1320)
        )
    }

    private func ms(_ value: Int64) -> CMTime {
        CMTime(value: value, timescale: 1000)
    }
}
