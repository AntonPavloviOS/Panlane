//
//  VideoExportPlanTests.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

@Suite("Vertical export geometry")
struct VideoExportPlanTests {

    // MARK: - Private Properties

    private let trackRange = CMTimeRange(start: .zero, end: ExportFixture.time(50))

    // MARK: - Tests

    @Test("The export matches the displayed source frame for every supported orientation")
    func orientations() throws {
        let transforms: [CGAffineTransform] = [
            .identity,
            .init(a: 0, b: 1, c: -1, d: 0, tx: 360, ty: 0),
            .init(a: -1, b: 0, c: 0, d: -1, tx: 640, ty: 360),
            .init(a: 0, b: -1, c: 1, d: 0, tx: 0, ty: 640),
            .init(a: -1, b: 0, c: 0, d: 1, tx: 640, ty: 0),
            .init(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: 360),
            .init(a: 0, b: 1, c: 1, d: 0, tx: 29, ty: -16),
            .init(a: 0, b: -1, c: -1, d: 0, tx: -19, ty: 9),
        ]

        for transform in transforms {
            let video = ExportFixture.video(transform: transform)
            try checkFrame(of: video)
        }
        try checkFrame(of: ExportFixture.video(size: CGSize(width: 2160, height: 4096)))
    }

    @Test("A right rotation sends the top left pixel to the top right")
    func rotatedCorners() throws {
        let video = ExportFixture.video(
            transform: CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 360, ty: 0)
        )
        let plan = try makePlan(video, quality: .fullHD)
        let transform = plan.transform(at: .zero)
        #expect(CGPoint.zero.applying(transform) == CGPoint(x: 1080, y: 0))
        #expect(CGPoint(x: 640, y: 360).applying(transform) == CGPoint(x: 0, y: 1920))
    }

    @Test("Ramps cover the track, including before selection and after subject loss")
    func delayedVideo() throws {
        let video = ExportFixture.video()
        let preview = try ExportFixture.preview(for: video, first: 10, last: 25)
        let range = CMTimeRange(start: ExportFixture.time(5), end: ExportFixture.time(50))
        let plan = try #require(
            VideoExportPlan(video: video, preview: preview, trackRange: range)
        )
        #expect(plan.timeRange == range)
        #expect(plan.timeRange.end < video.duration)
        #expect(plan.transform(at: range.start) == plan.transform(at: ExportFixture.time(10)))
        #expect(plan.transform(at: range.end) == plan.transform(at: ExportFixture.time(25)))
        #expect(plan.transform(at: range.start) != plan.transform(at: range.end))

        var cursor = range.start
        var previous = plan.transform(at: cursor)
        try plan.forEachRamp { interval, start, end in
            #expect(interval.start == cursor)
            #expect(interval.duration > .zero)
            #expect(start == previous)
            #expect(end == plan.transform(at: interval.end))
            previous = end
            cursor = interval.end
        }
        #expect(cursor == range.end)
    }

    @Test("A single observation creates one stationary instruction")
    func stationary() throws {
        let video = ExportFixture.video()
        let preview = try ExportFixture.preview(for: video, first: 10, last: 10)
        let plan = try #require(
            VideoExportPlan(video: video, preview: preview, trackRange: trackRange)
        )
        var count = 0
        try plan.forEachRamp { interval, start, end in
            #expect(interval == trackRange)
            #expect(start == end)
            count += 1
        }
        #expect(count == 1)
    }

    @Test("Five minutes of identical crop positions produce one instruction off center")
    func longStationaryTrack() throws {
        let end = RecoveryFixture.time(300_000)
        let video = ExportFixture.video(size: CGSize(width: 1920, height: 1080), frameCount: 7500)
        let tracking = try RecoveryFixture.pass(from: 0, until: 300_000, center: 0.37, reason: .videoEnd)
        let preview = try #require(ReframingPreview(tracking: tracking, video: video, videoTrackEnd: end))
        let range = CMTimeRange(start: .zero, end: end)
        let plan = try #require(
            VideoExportPlan(video: video, preview: preview, trackRange: range, quality: .fullHD)
        )
        #expect(preview.motionRange.end == tracking.track.samples.last?.frameTime)
        #expect(preview.motionRanges.first?.duration == .zero)
        #expect(plan.transform(at: RecoveryFixture.time(273_215)) == plan.transform(at: .zero))
        var count = 0
        try plan.forEachRamp { interval, start, finish in
            #expect(interval == range)
            #expect(start == finish)
            count += 1
        }
        #expect(count == 1)
    }

    @Test("A pan between two holds keeps both the movement and the stationary boundaries")
    func holdAndPan() throws {
        let first = try RecoveryFixture.pass(from: 0, until: 2000, center: 0.37)
        let last = try RecoveryFixture.pass(from: 2000, until: 8000, center: 0.64)
        let track = try #require(
            SubjectTrack(selection: first.track.selection, samples: first.track.samples + last.track.samples)
        )
        let video = RecoveryFixture.video
        let end = RecoveryFixture.videoEnd
        let timeline = TrackingTimeline(track: track, end: end, endReason: .videoEnd)
        let preview = try #require(ReframingPreview(tracking: timeline, video: video, videoTrackEnd: end))
        let range = CMTimeRange(start: .zero, end: end)
        let plan = try #require(VideoExportPlan(video: video, preview: preview, trackRange: range))
        #expect(plan.transform(at: .zero) == plan.transform(at: RecoveryFixture.time(1000)))
        #expect(plan.transform(at: end) == plan.transform(at: RecoveryFixture.time(6789)))
        #expect(plan.transform(at: .zero) != plan.transform(at: end))
        var cursor = range.start
        var moved = false
        try plan.forEachRamp { interval, start, finish in
            #expect(interval.start == cursor)
            #expect(interval.duration > .zero)
            if start != finish {
                moved = true
                #expect(interval.start >= RecoveryFixture.time(1000))
                #expect(interval.end <= RecoveryFixture.time(5000))
            }
            cursor = interval.end
        }
        #expect(moved)
        #expect(cursor == end)
    }

    @Test("Segments never overlap, even on clocks without a common timescale")
    func unrelatedClocks() throws {
        let clocks: [(movie: CMTimeScale, track: CMTimeScale)] = [
            (177_968, 74_452), (194_854, 155_804), (103_030, 52_970), (190_844, 12_528), (150_927, 26_025),
        ]

        for clock in clocks {
            let plan = try makePlan(movieClock: clock.movie, trackClock: clock.track)
            var cursor = plan.timeRange.start
            var count = 0
            try plan.forEachRamp { interval, _, _ in
                #expect(interval.start >= cursor)
                #expect(interval.duration > .zero)
                cursor = interval.end
                count += 1
            }
            #expect(count > 50)
            #expect(cursor <= plan.timeRange.end)
        }
    }

    @Test("Frame timing fallback", arguments: [Float(0), 24, 25, 29.97, 30, 59.94, 60])
    func frameTiming(rate: Float) throws {
        let plan = try makePlan(ExportFixture.video(rate: rate))
        let expected = rate > 0 ? Double(rate) : 30
        #expect(abs(plan.frameDuration.seconds - 1 / expected) < 0.000005)
    }

    @Test("Rejects an empty, truncated or mismatched video range")
    func invalidRange() throws {
        let video = ExportFixture.video()
        let preview = try ExportFixture.preview(for: video)
        let intervals: [CMTimeRange] = [
            .invalid, .zero,
            CMTimeRange(start: .zero, end: ExportFixture.time(49)),
            CMTimeRange(start: .zero, end: video.duration),
            CMTimeRange(start: ExportFixture.time(1), end: trackRange.end),
        ]

        for interval in intervals {
            #expect(VideoExportPlan(video: video, preview: preview, trackRange: interval) == nil)
        }
    }

    // MARK: - Helpers

    private func makePlan(
        _ video: ImportedVideo,
        quality: VideoExportQuality = .automatic
    ) throws -> VideoExportPlan {
        let preview = try ExportFixture.preview(for: video)
        return try #require(
            VideoExportPlan(
                video: video, preview: preview, trackRange: trackRange, quality: quality
            )
        )
    }

    private func makePlan(movieClock: CMTimeScale, trackClock: CMTimeScale) throws -> VideoExportPlan {
        let ticks = Int64(trackClock) / 30
        let trackEnd = CMTime(value: 90 * ticks, timescale: trackClock)
        let duration = trackEnd.convertScale(movieClock, method: .roundTowardZero)
        let boxes = (0 ..< 90).map { frame in
            CGRect(x: 0.4 + 0.3 * sin(Double(frame) * 0.05), y: 0.4, width: 0.1, height: 0.2)
        }
        let video = ImportedVideo(
            source: .sample(URL(fileURLWithPath: "/unused.mp4")),
            duration: duration,
            naturalSize: CGSize(width: 1920, height: 1080),
            preferredTransform: .identity,
            nominalFrameRate: 30
        )

        let paused = try #require(
            SubjectSelection(
                normalizedRect: boxes[0],
                frameTime: CMTime(value: 420_946_507, timescale: 1_000_000_000)
            )
        )
        let selection = try #require(paused.anchored(from: .zero, to: duration))
        let samples = boxes.enumerated().compactMap { index, box -> TrackingSample? in
            let time = CMTime(value: Int64(index) * ticks, timescale: trackClock)
            guard time >= selection.frameTime, time < duration else { return nil }
            return TrackingSample(frameTime: time, normalizedRect: box, confidence: 1)
        }
        let track = try #require(SubjectTrack(selection: selection, samples: samples))
        let timeline = TrackingTimeline(track: track, end: duration)
        let preview = try #require(ReframingPreview(tracking: timeline, video: video, videoTrackEnd: duration))
        let range = CMTimeRange(start: .zero, end: trackEnd)
        return try #require(VideoExportPlan(video: video, preview: preview, trackRange: range))
    }

    private func checkFrame(of video: ImportedVideo) throws {
        let preview = try ExportFixture.preview(for: video)
        let source = CGRect(origin: .zero, size: video.naturalSize)
        for quality in VideoExportQuality.allCases {
            let plan = try makePlan(video, quality: quality)
            for frame in [0, 1, 13, 25, 40, 49] {
                let time = ExportFixture.time(frame)
                let expected = preview.playerFrame(at: time, in: plan.renderSize)
                let actual = source.applying(plan.transform(at: time)).standardized
                #expect(abs(expected.minX - actual.minX) < 0.000001)
                #expect(abs(expected.minY - actual.minY) < 0.000001)
                #expect(abs(expected.width - actual.width) < 0.000001)
                #expect(abs(expected.height - actual.height) < 0.000001)
            }
        }
    }
}
