//
//  VideoExportQualityTests.swift
//  Panlane
//
//  Created by Anton on 12/27/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Export resolution and source reuse")
struct VideoExportQualityTests {

    // MARK: - Private Properties

    private let landscape = CGSize(width: 3840, height: 2160)
    private let portrait = CGSize(width: 2160, height: 3840)
    private let fullHD = CGSize(width: 1080, height: 1920)
    private let range = CMTimeRange(start: .zero, end: ExportFixture.time(50))

    // MARK: - Tests

    @Test("Auto uses the largest even 9:16 crop up to 4K without enlargement")
    func automaticSize() throws {
        let quality = VideoExportQuality.automatic
        let cases: [(CGSize, CGSize)] = [
            (portrait, portrait),
            (landscape, CGSize(width: 1206, height: 2144)),
            (fullHD, fullHD),
            (CGSize(width: 1920, height: 1080), CGSize(width: 594, height: 1056)),
            (CGSize(width: 1080, height: 2400), fullHD),
            (CGSize(width: 7680, height: 4320), portrait),
            (CGSize(width: 1001, height: 2001), CGSize(width: 990, height: 1760)),
        ]

        for (source, expected) in cases {
            let size = try #require(quality.renderSize(for: source))
            #expect(size == expected)
            #expect(size.width * 16 == size.height * 9)
            #expect(!quality.requiresUpscaling(for: source))
            #expect(Int(size.width).isMultiple(of: 2))
            #expect(Int(size.height).isMultiple(of: 2))
            let largerFits = size.width + 18 <= source.width && size.height + 32 <= source.height
            #expect(!largerFits || size == portrait)
        }
    }

    @Test("Explicit sizes are stable and only warn when the crop must be enlarged")
    func fixedSizes() {
        let small = CGSize(width: 720, height: 1280)
        #expect(VideoExportQuality.hd720.renderSize(for: portrait) == small)
        #expect(VideoExportQuality.fullHD.renderSize(for: portrait) == fullHD)
        #expect(VideoExportQuality.ultraHD.renderSize(for: landscape) == portrait)
        #expect(VideoExportQuality.ultraHD.requiresUpscaling(for: landscape))
        #expect(!VideoExportQuality.ultraHD.requiresUpscaling(for: portrait))
        #expect(!VideoExportQuality.fullHD.requiresUpscaling(for: landscape))
        #expect(VideoExportQuality.fullHD.requiresUpscaling(for: small))
        #expect(VideoExportQuality.hd720.requiresUpscaling(for: CGSize(width: 500, height: 1800)))
    }

    @Test("Invalid dimensions never reach the encoder")
    func invalidInput() {
        for quality in VideoExportQuality.allCases {
            #expect(quality.renderSize(for: .zero) == nil)
            #expect(quality.renderSize(for: CGSize(width: -1, height: 100)) == nil)
            #expect(quality.renderSize(for: CGSize(width: 100, height: CGFloat.nan)) == nil)
            #expect(quality.renderSize(for: CGSize(width: CGFloat.infinity, height: 100)) == nil)
        }
        let tiny = CGSize(width: 17, height: 32)
        #expect(VideoExportQuality.automatic.renderSize(for: tiny) == nil)
    }

    @Test("Display rotation is applied before choosing resolution and passthrough")
    func rotatedSource() throws {
        let rotation = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 2160, ty: 0)
        let video = ExportFixture.video(
            size: landscape, transform: rotation, rate: 60, frameCount: 50
        )
        let preview = try ExportFixture.preview(for: video)
        let plan = try #require(
            VideoExportPlan(video: video, preview: preview, trackRange: range)
        )
        #expect(plan.canPassThrough)
        #expect(plan.renderSize == portrait)
        #expect(abs(plan.frameDuration.seconds - 1.0 / 60) < 0.000001)
        let resized = try #require(
            VideoExportPlan(video: video, preview: preview, trackRange: range, quality: .fullHD)
        )
        #expect(!resized.canPassThrough)
        #expect(resized.renderSize == fullHD)
        var count = 0
        try resized.forEachRamp { interval, start, end in
            count += 1
            #expect(start == end)
            #expect(interval == range)
        }
        #expect(count == 1)
    }

    @Test("Trimming or moving the crop requires a composition")
    func needsComposition() throws {
        let tail = ExportFixture.video(size: portrait)
        let wide = ExportFixture.video(size: landscape, frameCount: 50)
        for video in [tail, wide] {
            let preview = try ExportFixture.preview(for: video)
            let plan = try #require(
                VideoExportPlan(video: video, preview: preview, trackRange: range)
            )
            #expect(!plan.canPassThrough)
            #expect(plan.timeRange == range)
        }

        let delayed = ExportFixture.video(size: portrait, frameCount: 50)
        let preview = try ExportFixture.preview(for: delayed, first: 8)
        let late = CMTimeRange(start: ExportFixture.time(5), end: range.end)
        let plan = try #require(
            VideoExportPlan(video: delayed, preview: preview, trackRange: late)
        )
        #expect(!plan.canPassThrough)
    }

    @Test("Every quality follows the moving subject in a landscape 4K clip")
    func landscapeMotion() throws {
        let video = ExportFixture.video(size: landscape, rate: 59.97, frameCount: 50)
        let preview = try ExportFixture.preview(for: video)
        for quality in VideoExportQuality.allCases {
            let plan = try #require(
                VideoExportPlan(
                    video: video, preview: preview, trackRange: range, quality: quality
                )
            )
            #expect(!plan.canPassThrough)
            var moves = false
            try plan.forEachRamp { _, start, end in
                if start != end { moves = true }
            }
            #expect(moves)
        }
    }
}
