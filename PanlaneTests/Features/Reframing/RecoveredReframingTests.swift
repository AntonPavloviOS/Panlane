//
//  RecoveredReframingTests.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Recovered camera path")
struct RecoveredReframingTests {

    // MARK: - Nested Types

    private typealias Fixture = RecoveryFixture

    // MARK: - Tests

    @Test("Recovery preserves the first pass and holds before a smooth transition")
    func longGap() throws {
        let first = try Fixture.pass(from: 200, until: 1200, center: 0.2)
        let second = try Fixture.pass(from: 4000, until: 6000, center: 0.8)
        let original = try path(first)
        let recovered = try path(first.appending(second))

        for tick in stride(from: Int64(200), through: 2000, by: 40) {
            let time = Fixture.time(tick)
            #expect(recovered.normalizedCropRect(at: time) == original.normalizedCropRect(at: time))
        }

        let during = try #require(recovered.normalizedCropRect(at: Fixture.time(3200)))
        let after = try #require(recovered.normalizedCropRect(at: Fixture.time(5960)))
        #expect(during.midX > 0.3 && during.midX < 0.7)
        #expect(abs(after.midX - 0.8) < 0.02)
        #expect(recovered.normalizedCropRect(at: Fixture.time(7999)) == after)
        #expect(recovered.normalizedCropRect(at: Fixture.videoEnd) == nil)
        #expect(recovered.normalizedCropRect(at: Fixture.time(3200)) == during)
    }

    @Test("Even adjacent recoveries respect motion limits", arguments: [Int64(0), 40, 1800])
    func transitionLimits(gap: Int64) throws {
        let first = try Fixture.pass(from: 0, until: 1000, center: 0.2)
        let second = try Fixture.pass(from: 1000 + gap, until: 5800, center: 0.8)
        let third = try Fixture.pass(from: 5800, until: 8000, center: 0.3, reason: .videoEnd)
        let timeline = try first.appending(second).appending(third)
        let motion = try path(timeline)
        var previous = try #require(motion.normalizedCropRect(at: .zero))
        var velocity: CGFloat = 0
        var peakSpeed: CGFloat = 0
        var peakAcceleration: CGFloat = 0
        for tick in 1 ..< 960 {
            let time = CMTime(value: Int64(tick), timescale: 120)
            let crop = try #require(motion.normalizedCropRect(at: time))
            let speed = (crop.minX - previous.minX) * 120 / crop.width
            peakSpeed = max(peakSpeed, abs(speed))
            peakAcceleration = max(peakAcceleration, abs(speed - velocity) * 120)
            velocity = speed
            previous = crop
        }
        #expect(peakSpeed > 0.5 && peakSpeed <= 1.500001)
        #expect(peakAcceleration <= 10.000001)
        #expect(abs(previous.midX - 0.3) < 0.02)
    }

    @Test("Export uses the same positions as preview through both gaps and trims the audio tail")
    func exportMatchesPreview() throws {
        let first = try Fixture.pass(from: 200, until: 1200, center: 0.2)
        let second = try Fixture.pass(from: 2800, until: 4100, center: 0.8)
        let third = try Fixture.pass(from: 6100, until: 8000, center: 0.3, reason: .videoEnd)
        let timeline = try first.appending(second).appending(third)
        let preview = try #require(
            ReframingPreview(tracking: timeline, video: Fixture.video, videoTrackEnd: Fixture.videoEnd)
        )
        let plan = try #require(
            VideoExportPlan(
                video: Fixture.video,
                preview: preview,
                trackRange: CMTimeRange(start: .zero, end: Fixture.videoEnd)
            )
        )
        try #require(preview.motionRanges.count == 3)
        #expect(preview.motionRanges[1].start >= first.end)
        #expect(preview.motionRanges[1].start < second.start)
        #expect(preview.motionRange.start == first.start)
        #expect(preview.motionRange.end == third.track.samples.last?.frameTime)
        #expect(preview.isPastVideo(at: Fixture.videoEnd))
        #expect(!plan.canPassThrough)
        #expect(plan.timeRange.end == Fixture.videoEnd)

        var cursor = plan.timeRange.start
        var previous = plan.transform(at: cursor)
        var movedRight = false
        var movedLeft = false
        try plan.forEachRamp { range, start, end in
            #expect(range.start == cursor)
            #expect(range.end > range.start)
            #expect(start == previous)
            let frame = preview.playerFrame(at: range.end, in: plan.renderSize)
            #expect(abs(end.tx - frame.minX) < 0.000001)
            #expect(abs(end.ty - frame.minY) < 0.000001)
            if end.tx < start.tx - 0.01 { movedRight = true }
            if end.tx > start.tx + 0.01 { movedLeft = true }
            previous = end
            cursor = range.end
        }
        #expect(cursor == Fixture.videoEnd)
        #expect(movedRight && movedLeft)
    }

    // MARK: - Private Methods

    private func path(_ tracking: TrackingTimeline) throws -> ReframingTimeline {
        let geometry = try #require(ReframingGeometry(displaySize: Fixture.video.displaySize))
        return try #require(
            ReframingTimeline(tracking: tracking, geometry: geometry, videoTrackEnd: Fixture.videoEnd)
        )
    }
}
