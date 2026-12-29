//
//  ReframingAspectRatioTests.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Aspect ratio selection and export")
struct ReframingAspectRatioTests {

    // MARK: - Private Properties

    private let range = CMTimeRange(start: .zero, end: ExportFixture.time(50))
    private let landscape = CGSize(width: 3840, height: 2160)
    private let portrait = CGSize(width: 1080, height: 1920)

    // MARK: - Tests

    @Test(
        "Each crop fills one source axis and stays in bounds at the edges",
        arguments: ReframingAspectRatio.allCases
    )
    func cropGeometry(ratio: ReframingAspectRatio) throws {
        for source in [landscape, portrait, CGSize(width: 1440, height: 1440)] {
            let geometry = try #require(ReframingGeometry(displaySize: source, aspectRatio: ratio))
            for origin in [CGFloat(0), 0.45, 0.9] {
                let box = CGRect(x: origin, y: origin, width: 0.1, height: 0.1)
                let crop = try #require(geometry.normalizedCropRect(for: box))
                #expect(crop.minX >= 0 && crop.minY >= 0)
                #expect(crop.maxX <= 1 && crop.maxY <= 1)
                #expect(crop.width == 1 || crop.height == 1)
                #expect(crop.contains(CGPoint(x: box.midX, y: box.midY)))
                let width = source.width * crop.width
                let height = source.height * crop.height
                #expect(abs(width * ratio.size.height - height * ratio.size.width) < 0.000001)
            }
        }
    }

    @Test("Auto fits the source and each fixed resolution retains the requested proportions")
    func dimensions() {
        struct DimensionCase {
            let ratio: ReframingAspectRatio
            let autoSize: CGSize
            let heights: [CGFloat]
        }

        let cases: [DimensionCase] = [
            .init(ratio: .nineBySixteen, autoSize: CGSize(width: 1206, height: 2144), heights: [1280, 1920, 3840]),
            .init(ratio: .fourByFive, autoSize: CGSize(width: 1728, height: 2160), heights: [900, 1350, 2700]),
            .init(ratio: .square, autoSize: CGSize(width: 2160, height: 2160), heights: [720, 1080, 2160]),
        ]
        let qualities: [VideoExportQuality] = [.hd720, .fullHD, .ultraHD]
        let widths: [CGFloat] = [720, 1080, 2160]
        let automatic = VideoExportQuality.automatic

        for testCase in cases {
            let ratio = testCase.ratio
            #expect(automatic.renderSize(for: landscape, aspectRatio: ratio) == testCase.autoSize)

            for index in qualities.indices {
                let size = qualities[index].renderSize(for: landscape, aspectRatio: ratio)
                #expect(size == CGSize(width: widths[index], height: testCase.heights[index]))
            }
        }

        let large = CGSize(width: 7680, height: 4320)
        #expect(automatic.renderSize(for: large, aspectRatio: .fourByFive) == CGSize(width: 2160, height: 2700))
        #expect(!VideoExportQuality.ultraHD.requiresUpscaling(for: landscape, aspectRatio: .square))
        #expect(VideoExportQuality.ultraHD.requiresUpscaling(for: landscape, aspectRatio: .fourByFive))
    }

    @Test("Odd sizes round down to even pixels, never above the crop", arguments: ReframingAspectRatio.allCases)
    func oddDimensions(ratio: ReframingAspectRatio) throws {
        let quality = VideoExportQuality.automatic
        let source = CGSize(width: 973, height: 1159)
        let size = try #require(quality.renderSize(for: source, aspectRatio: ratio))
        #expect(ratio.matches(size))
        #expect(Int(size.width).isMultiple(of: 2))
        #expect(Int(size.height).isMultiple(of: 2))
        #expect(size.width <= source.width && size.height <= source.height)
        let wider = size.width + 2 * ratio.size.width
        let taller = size.height + 2 * ratio.size.height
        #expect(wider > source.width || taller > source.height)
        #expect(quality.renderSize(for: ratio.size, aspectRatio: ratio) == nil)
    }

    @Test("A format change preserves the known loss boundary without reading the source again")
    func switchAfterLoss() async throws {
        let video = ExportFixture.video()
        let tracking = try ExportFixture.tracking(first: 5, last: 22)
        let original = try #require(
            ReframingPreview(tracking: tracking, video: video, videoTrackEnd: range.end)
        )
        #expect(original.aspectRatio == .nineBySixteen)
        let moment = ExportFixture.time(18)
        let viewport = CGSize(width: 180, height: 320)
        let expected = original.playerFrame(at: moment, in: viewport)
        for ratio in [ReframingAspectRatio.fourByFive, .square, .nineBySixteen] {
            // The fixture has no file on disk. Reusing the video end must avoid a second read.
            let preview = try await ReframingPreview.prepare(
                tracking: tracking, video: video, aspectRatio: ratio, knownVideoTrackEnd: original.videoTrackEnd
            )
            #expect(preview.motionRange == original.motionRange)
            #expect(preview.videoTrackEnd == range.end)
            let layout = ReframingLayout.Context.library.layout(for: nil, preview: preview)
            #expect(layout.aspectSize(for: video.displaySize) == ratio.size)
            #expect(ReframingLayout.Context.library.canExport(layout))
            let held = preview.playerFrame(at: ExportFixture.time(22), in: ratio.size)
            #expect(preview.playerFrame(at: ExportFixture.time(48), in: ratio.size) == held)
            if ratio == .nineBySixteen {
                #expect(preview.playerFrame(at: moment, in: viewport) == expected)
            }
        }
    }

    @Test("Both comparison panes use the same shape and scale", arguments: ReframingAspectRatio.allCases)
    func demo(ratio: ReframingAspectRatio) throws {
        let video = ExportFixture.video()
        let preview = try ExportFixture.preview(for: video, aspectRatio: ratio)
        let context = ReframingLayout.Context.demo
        let layout = context.layout(for: nil, preview: preview)
        #expect(layout.mode == .compare)
        #expect(!context.canExport(layout))
        let pane = ratio.dimensions(forWidth: 180)
        let bounds = CGSize(width: 2 * pane.width + 8, height: pane.height)
        let frames = layout.frames(at: .zero, in: bounds, spacing: 8)
        #expect(frames.pane == pane)
        #expect(frames.center?.size == frames.player.size)
        #expect(frames.player == preview.playerFrame(at: .zero, in: pane))
    }

    @Test(
        "Rotated native clips only pass through when the chosen shape matches",
        arguments: ReframingAspectRatio.allCases
    )
    func rotation(ratio: ReframingAspectRatio) throws {
        let display = ratio.dimensions(forWidth: 1080)
        let rotation = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: display.width, ty: 0)
        let video = ExportFixture.video(
            size: CGSize(width: display.height, height: display.width), transform: rotation, frameCount: 50
        )
        for target in ReframingAspectRatio.allCases {
            let preview = try ExportFixture.preview(for: video, aspectRatio: target)
            let plan = try #require(VideoExportPlan(video: video, preview: preview, trackRange: range))
            #expect(plan.canPassThrough == (ratio == target))
            #expect(target.matches(plan.renderSize))
            if target == ratio {
                #expect(plan.renderSize == display)
            }
        }
    }

    @Test(
        "Reframing a native 9:16 video produces vertical pans in the saved crop",
        arguments: [ReframingAspectRatio.fourByFive, .square]
    )
    func verticalPan(ratio: ReframingAspectRatio) throws {
        let video = ExportFixture.video(size: portrait, frameCount: 50)
        let samples = try (0 ..< 50).map { frame in
            let top = 0.15 + 0.6 * CGFloat(frame) / 49
            let rect = CGRect(x: 0.45, y: top, width: 0.1, height: 0.1)
            return try #require(
                TrackingSample(frameTime: ExportFixture.time(frame), normalizedRect: rect, confidence: 1)
            )
        }
        let first = try #require(samples.first)
        let selection = try #require(SubjectSelection(normalizedRect: first.normalizedRect, frameTime: .zero))
        let track = try #require(SubjectTrack(selection: selection, samples: samples))
        let tracking = TrackingTimeline(track: track, end: range.end)
        let preview = try #require(
            ReframingPreview(tracking: tracking, video: video, videoTrackEnd: range.end, aspectRatio: ratio)
        )

        for quality in VideoExportQuality.allCases {
            let plan = try #require(
                VideoExportPlan(video: video, preview: preview, trackRange: range, quality: quality)
            )
            #expect(!plan.canPassThrough)
            var moved = false
            var cursor = range.start
            try plan.forEachRamp { interval, start, end in
                let frame = preview.playerFrame(at: interval.end, in: plan.renderSize)
                #expect(interval.start == cursor)
                #expect(abs(end.ty - frame.minY) < 0.000001)
                #expect(abs(end.tx - frame.minX) < 0.000001)
                #expect(abs(end.a - end.d) < 0.000001)
                if end.ty < start.ty { moved = true }
                cursor = interval.end
            }
            #expect(moved)
            #expect(cursor == range.end)
        }
    }
}
