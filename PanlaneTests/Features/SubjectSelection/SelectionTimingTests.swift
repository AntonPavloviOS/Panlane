//
//  SelectionTimingTests.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Selection timing")
struct SelectionTimingTests {

    // MARK: - Private Properties

    private let rect = CGRect(x: 0.4, y: 0.4, width: 0.1, height: 0.2)
    private let paused = CMTime(value: 523_456_789, timescale: 1_000_000_000)

    // MARK: - Tests

    @Test("No clip length can round the end of the track")
    func exactEnd() throws {
        let selection = try makeSelection(at: paused)
        for ticks in Int64(600) ..< 1800 {
            let end = CMTime(value: ticks, timescale: 600)
            let anchored = try #require(selection.anchored(from: .zero, to: end))
            #expect(CMTimeRange(start: anchored.frameTime, end: end).end == end)
            #expect(anchored.frameTime <= paused)
            #expect(CMTimeSubtract(paused, anchored.frameTime).seconds < 1.0 / 600)
        }
    }

    @Test("A coarse clock keeps the selected moment", arguments: [Int32(1), 7, 24, 25, 600, 30_000, .max])
    func coarseClock(timescale: Int32) throws {
        let end = CMTime(value: 9 * Int64(timescale), timescale: timescale)
        let selection = try makeSelection(at: paused)
        let anchored = try #require(selection.anchored(from: .zero, to: end))
        #expect(anchored.normalizedRect == rect)
        #expect(anchored.frameTime <= paused)
        #expect(CMTimeSubtract(paused, anchored.frameTime).seconds < 1.0 / 600)
        #expect(CMTimeRange(start: anchored.frameTime, end: end).end == end)
    }

    @Test(
        "The frame on screen stays selected at every common frame rate",
        arguments: [
            CMTime(value: 1001, timescale: 24_000),
            CMTime(value: 1, timescale: 24),
            CMTime(value: 1, timescale: 25),
            CMTime(value: 1001, timescale: 30_000),
            CMTime(value: 1, timescale: 30),
            CMTime(value: 1001, timescale: 60_000),
            CMTime(value: 1, timescale: 60),
            CMTime(value: 1, timescale: 120),
            CMTime(value: 1, timescale: 240),
        ]
    )
    func frameBoundary(duration: CMTime) throws {
        let end = CMTime(value: 6000, timescale: 600)
        for frame in Int64(1) ..< 200 {
            let start = CMTime(value: frame * duration.value, timescale: duration.timescale)

            let time = start.convertScale(1_000_000_000, method: .roundAwayFromZero)
            let selection = try makeSelection(at: time)
            let anchored = try #require(selection.anchored(from: .zero, to: end))
            #expect(anchored.frameTime == start)
        }
    }

    @Test("A selection made before a delayed first frame starts with that frame")
    func delayedTrack() throws {
        let start = CMTime(value: 21, timescale: 1000)
        let end = CMTime(value: 1200, timescale: 600)
        let selection = try makeSelection(at: .zero)
        let anchored = try #require(selection.anchored(from: start, to: end))
        #expect(anchored.frameTime == start)
    }

    @Test("Nothing can be tracked at or after the end of the video track")
    func afterEnd() throws {
        let end = CMTime(value: 1200, timescale: 600)
        for time in [end, CMTime(value: 3, timescale: 1)] {
            let late = try makeSelection(at: time)
            #expect(late.anchored(from: .zero, to: end) == nil)
        }
        let selection = try makeSelection(at: .zero)
        #expect(selection.anchored(from: end, to: end) == nil)
        #expect(selection.anchored(from: .zero, to: .indefinite) == nil)
        #expect(selection.anchored(from: .invalid, to: end) == nil)
    }

    // MARK: - Private Methods

    private func makeSelection(at time: CMTime) throws -> SubjectSelection {
        try #require(SubjectSelection(normalizedRect: rect, frameTime: time))
    }
}
