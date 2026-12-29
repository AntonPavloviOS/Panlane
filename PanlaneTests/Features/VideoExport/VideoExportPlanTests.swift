//
//  VideoExportPlanTests.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreGraphics
import CoreMedia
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
