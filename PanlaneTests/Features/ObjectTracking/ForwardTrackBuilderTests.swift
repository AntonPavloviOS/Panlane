//
//  ForwardTrackBuilderTests.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Forward tracking reliability")
struct ForwardTrackBuilderTests {

    // MARK: - Private Properties

    private let subject = CGRect(
        x: 0.376,
        y: 0.280,
        width: 0.216,
        height: 0.411
    )

    private let edge = CGRect(
        x: 0.346,
        y: 0.760,
        width: 0.228,
        height: 0.240
    )

    // MARK: - Tracking Loss

    @Test("Stops at the first weak Polaroid observation, keeping only reliable samples")
    func polaroidExit() throws {
        var builder = try makeBuilder()

        try builder.append(
            at: ms(880),
            rect: subject,
            confidence: 0.878
        )

        try builder.append(
            at: ms(4200),
            rect: edge,
            confidence: 0.002
        )

        for timestamp in [4240, 4280, 4320, 4360] {
            try builder.append(
                at: ms(Int64(timestamp)),
                rect: edge,
                confidence: 0.001
            )
        }

        do {
            try builder.append(
                at: ms(4400),
                rect: edge,
                confidence: 0.001
            )

            Issue.record("Expected the loss to be confirmed at 4.40 s")
        } catch ObjectTrackingError.subjectLost(let time, let partial) {
            #expect(time == ms(4200))

            let track = try #require(partial)

            #expect(track.samples.map(\.frameTime) == [ms(880)])
        }
    }

    // MARK: - Recovery

    @Test("Skips weak frames, then restarts the timer after recovery")
    func recovery() throws {
        var builder = try makeBuilder()

        try builder.append(at: ms(0), rect: subject, confidence: 0.9)
        try builder.append(at: ms(40), rect: edge, confidence: 0.001)
        try builder.append(at: ms(80), rect: nil, confidence: 0)
        try builder.append(at: ms(160), rect: edge, confidence: 0.03)
        try builder.append(at: ms(200), rect: subject, confidence: 0.8)
        try builder.append(at: ms(240), rect: edge, confidence: 0.002)
        try builder.append(at: ms(360), rect: subject, confidence: 0.85)

        let track = try builder.finish(at: ms(400))

        #expect(
            track.samples.map(\.frameTime) == [
                ms(0),
                ms(200),
                ms(360),
            ]
        )
    }

    @Test(
        "Recovers only when the gap is shorter than 200 ms",
        arguments: [Int64(199), 200, 201, 440]
    )
    func recoveryBoundary(gap: Int64) throws {
        var builder = try makeBuilder()
        try builder.append(at: .zero, rect: subject, confidence: 0.9)

        for milliseconds in [Int64(40), 80, 120, 160, 200] {
            try builder.append(
                at: ms(milliseconds),
                rect: nil,
                confidence: 0
            )
        }

        let recovery = ms(40 + gap)
        do {
            try builder.append(at: recovery, rect: subject, confidence: 0.9)
            #expect(gap < 200)

            let track = try builder.finish(at: ms(80 + gap))
            #expect(track.samples.last?.frameTime == recovery)
        } catch ObjectTrackingError.subjectLost(let time, let partial) {
            #expect(gap >= 200)
            #expect(time == ms(40))

            let track = try #require(partial)
            #expect(track.samples.map(\.frameTime) == [ms(0)])
        }
    }

    // MARK: - Frame Boundaries

    @Test("A stationary box touching the edge is valid when confidence is high")
    func reliableAtEdge() throws {
        var builder = try makeBuilder()

        for index in 0 ..< 10 {
            try builder.append(
                at: ms(Int64(index * 40)),
                rect: edge,
                confidence: 0.9
            )
        }

        let track = try builder.finish(at: ms(400))

        #expect(track.samples.count == 10)
    }

    // MARK: - Frame Rates

    @Test(
        "Uses video time across frame rates",
        arguments: [25, 30, 60]
    )
    func frameRates(fps: Int) throws {
        var builder = try makeBuilder()

        try builder.append(
            at: .zero,
            rect: subject,
            confidence: 0.9
        )

        let scale = CMTimeScale(fps)
        let start = CMTime(value: 1, timescale: scale)

        for frameIndex in 1 ... (fps / 5) {
            let time = CMTime(
                value: Int64(frameIndex),
                timescale: scale
            )

            try builder.append(
                at: time,
                rect: edge,
                confidence: 0.001
            )
        }

        let confirmation = CMTime(
            value: Int64(1 + fps / 5),
            timescale: scale
        )

        do {
            try builder.append(
                at: confirmation,
                rect: edge,
                confidence: 0.001
            )

            Issue.record("Expected a loss after 200 ms")
        } catch ObjectTrackingError.subjectLost(let time, let partial) {
            #expect(time == start)
            #expect(partial?.samples.count == 1)
        }
    }

    // MARK: - End of Video

    @Test("An audio tail does not extend a short loss at the end of the video")
    func shortLossBeforeAudioTail() throws {
        var builder = try makeBuilder()
        try builder.append(at: ms(1880), rect: subject, confidence: 0.9)
        try builder.append(at: ms(1920), rect: nil, confidence: 0)
        try builder.append(at: ms(1960), rect: nil, confidence: 0)

        let range = try VideoFrameReader.readingRange(
            requested: CMTimeRange(start: .zero, end: ms(3000)),
            track: CMTimeRange(start: .zero, end: ms(2000))
        )
        let result = try builder.finish(at: range.end)

        #expect(result.samples.map(\.frameTime) == [ms(1880)])
    }

    @Test("Confirms a pending loss if the last frame reaches the limit at EOF")
    func lossAtEnd() throws {
        var builder = try makeBuilder()

        try builder.append(
            at: .zero,
            rect: subject,
            confidence: 0.91
        )

        for timestamp in [40, 80, 120, 160, 200] {
            try builder.append(
                at: ms(Int64(timestamp)),
                rect: nil,
                confidence: 0
            )
        }

        do {
            _ = try builder.finish(at: ms(240))

            Issue.record("Expected loss at the first missing frame")
        } catch ObjectTrackingError.subjectLost(let time, let partial) {
            #expect(time == ms(40))
            #expect(partial?.samples.count == 1)
        }
    }

    // MARK: - Warmup

    @Test("Does not start the loss timer for missing warm-up frames")
    func warmup() throws {
        var builder = try makeBuilder(warmupFrames: 2)

        try builder.append(at: .zero, rect: nil, confidence: 0)
        try builder.append(at: ms(40), rect: nil, confidence: 0)
        try builder.append(at: ms(80), rect: subject, confidence: 0)
        try builder.append(at: ms(200), rect: edge, confidence: 0.002)
        try builder.append(at: ms(240), rect: subject, confidence: 0.8)

        let track = try builder.finish(at: ms(280))

        #expect(track.samples.map(\.frameTime) == [ms(240)])
    }

}

// MARK: - Input Validation

extension ForwardTrackBuilderTests {

    // MARK: - Tests

    @Test("Rejects duplicate timestamps even during a dropout")
    func invalidOrder() throws {
        var builder = try makeBuilder()

        try builder.append(
            at: .zero,
            rect: subject,
            confidence: 0.9
        )

        try builder.append(
            at: ms(40),
            rect: nil,
            confidence: 0
        )

        #expect(throws: ObjectTrackingError.invalidTimeline) {
            try builder.append(
                at: ms(40),
                rect: subject,
                confidence: 0.9
            )
        }
    }

    // MARK: - Outside Frame

    @Test("Strong observations outside the frame cannot keep a track alive")
    func fullyOutside() throws {
        var builder = try makeBuilder()

        let outside = CGRect(
            x: 0.3,
            y: 1.1,
            width: 0.2,
            height: 0.2
        )

        try builder.append(
            at: .zero,
            rect: outside,
            confidence: 0.9
        )

        #expect(
            throws: ObjectTrackingError.subjectLost(
                at: .zero,
                partialTrack: nil
            )
        ) {
            try builder.append(
                at: ms(200),
                rect: outside,
                confidence: 0.9
            )
        }
    }

    // MARK: - Confidence Validation

    @Test("A value at the threshold is accepted, a weaker isolated value is skipped")
    func confidenceBoundary() throws {
        var builder = try makeBuilder()

        try builder.append(at: .zero, rect: subject, confidence: 0.9)
        try builder.append(at: ms(40), rect: edge, confidence: 0.099)
        try builder.append(at: ms(80), rect: subject, confidence: 0.10)

        let track = try builder.finish(at: ms(120))

        #expect(
            track.samples.map(\.frameTime) == [
                ms(0),
                ms(80),
            ]
        )
    }

    @Test("Rejects nonfinite confidence instead of treating it as a weak detection")
    func invalidConfidence() throws {
        var builder = try makeBuilder()

        #expect(
            throws: ObjectTrackingError.invalidObservation(at: .zero)
        ) {
            try builder.append(
                at: .zero,
                rect: subject,
                confidence: .nan
            )
        }
    }

    // MARK: - Helpers

    private func makeBuilder(
        warmupFrames: Int = 0
    ) throws -> ForwardTrackBuilder {
        let selection = try #require(
            SubjectSelection(
                normalizedRect: subject,
                frameTime: .zero
            )
        )

        return ForwardTrackBuilder(
            selection: selection,
            warmupFrames: warmupFrames
        )
    }

    private func ms(_ value: Int64) -> CMTime {
        CMTime(value: value, timescale: 1000)
    }
}
