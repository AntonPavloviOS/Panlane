//
//  ReframingLayoutTests.swift
//  Panlane
//
//  Created by Anton on 12/27/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

@Suite("Side-by-side crop comparison")
struct ReframingLayoutTests {

    // MARK: - Private Properties

    private let source = CGSize(width: 1920, height: 1080)
    private let bounds = CGSize(width: 368, height: 340)
    private let pane = CGSize(width: 180, height: 320)

    // MARK: - Tests

    @Test("Library videos open in 9:16 and only the reframed result can be exported")
    func libraryPreview() throws {
        let context = ReframingLayout.Context.library
        let preview = try makePreview()
        let initial = context.layout(for: nil, preview: preview)
        let original = context.layout(for: .original, preview: preview)
        let reframed = context.layout(for: .reframed, preview: preview)

        #expect(!context.allowsComparison)
        #expect(initial.mode == .reframed)
        #expect(context.canExport(initial))
        #expect(original.mode == .original)
        #expect(!context.canExport(original))
        #expect(reframed.mode == .reframed)
        #expect(context.canExport(reframed))
    }

    @Test("A previous demo selection cannot enable comparison for a library video")
    func staleComparison() throws {
        let context = ReframingLayout.Context.library
        let layout = context.layout(for: .compare, preview: try makePreview())
        #expect(layout.mode == .reframed)
        #expect(layout.frames(at: .zero, in: bounds, spacing: 8).center == nil)
    }

    @Test("The built-in sample opens in Compare and keeps export hidden")
    func samplePreview() throws {
        let context = ReframingLayout.Context(source: .sample(URL(fileURLWithPath: "/sample.mp4")))
        let preview = try makePreview()
        let initial = context.layout(for: nil, preview: preview)

        #expect(context.allowsComparison)
        #expect(initial.mode == .compare)
        #expect(initial.frames(at: .zero, in: bounds, spacing: 8).center != nil)
        for mode in [ReframingLayout.Mode.original, .reframed, .compare] {
            let layout = context.layout(for: mode, preview: preview)
            #expect(layout.mode == mode)
            #expect(!context.canExport(layout))
        }
    }

    @Test("Both sources keep the original visible until preparation succeeds")
    func preparingPreview() {
        for context in [ReframingLayout.Context.library, .demo] {
            let layout = context.layout(for: nil, preview: nil)
            #expect(layout.mode == .original)
            #expect(!context.canExport(layout))
        }
    }

    @Test("The original and unprepared modes preserve the full video")
    func original() throws {
        let preview = try makePreview()
        let layouts = [
            ReframingLayout(),
            ReframingLayout(mode: .original, preview: preview),
            ReframingLayout(mode: .compare),
            ReframingLayout(mode: .reframed),
        ]
        for layout in layouts {
            let frames = layout.frames(at: .zero, in: source, spacing: 8)
            #expect(layout.mode == .original)
            #expect(layout.preview == nil)
            #expect(layout.aspectSize(for: source) == source)
            #expect(frames.pane == source)
            #expect(frames.player == CGRect(origin: .zero, size: source))
            #expect(frames.center == nil)
        }
    }

    @Test("The automatic pane matches the single 9:16 preview when seeking or replaying")
    func compare() throws {
        let preview = try makePreview()
        let reframed = ReframingLayout(mode: .reframed, preview: preview)
        let pair = ReframingLayout(mode: .compare, preview: preview)

        #expect(reframed.aspectSize(for: source) == CGSize(width: 9, height: 16))
        #expect(pair.aspectSize(for: source) == CGSize(width: 18, height: 16))
        let start = pair.frames(at: .zero, in: bounds, spacing: 8)
        let center = try #require(start.center)
        #expect(abs(center.midX - pane.width / 2) < 0.000001)
        #expect(center.midY == pane.height / 2)
        #expect(center.minX < start.player.minX)

        for tick in [0, 250, 700, 1000, 1999, 700, 0] {
            let moment = time(tick)
            let single = reframed.frames(at: moment, in: pane, spacing: 8)
            let both = pair.frames(at: moment, in: bounds, spacing: 8)
            #expect(single.center == nil)
            #expect(both.pane == pane)
            #expect(both.center == center)
            #expect(both.player.size == center.size)
            #expect(both.player == single.player)
            #expect(both.player == preview.playerFrame(at: moment, in: pane))
        }

        let moved = pair.frames(at: time(1000), in: bounds, spacing: 8)
        #expect(moved.player.minX < start.player.minX)
    }

    @Test("A partial track holds both crops before selection and after loss")
    func partialTrack() throws {
        let layout = ReframingLayout(mode: .compare, preview: try makePreview())
        let start = layout.frames(at: time(250), in: bounds, spacing: 8)
        let last = layout.frames(at: time(1000), in: bounds, spacing: 8)
        #expect(layout.frames(at: .zero, in: bounds, spacing: 8) == start)
        #expect(layout.frames(at: time(1900), in: bounds, spacing: 8) == last)
        #expect(layout.frames(at: .invalid, in: bounds, spacing: 8) == start)
        #expect(layout.preview?.isPastVideo(at: time(1999)) == false)
        #expect(layout.preview?.isPastVideo(at: time(2000)) == true)
    }

    @Test("A rotated source with a 9:16 display fills both panes identically")
    func portrait() throws {
        let rotation = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 1080, ty: 0)
        let preview = try makePreview(transform: rotation)
        let layout = ReframingLayout(mode: .compare, preview: preview)
        for tick in [0, 700, 1250] {
            let frames = layout.frames(at: time(tick), in: bounds, spacing: 8)
            #expect(frames.center == frames.player)
            #expect(frames.player == CGRect(origin: .zero, size: pane))
        }
    }

    @Test("A tall source moves vertically while the fixed crop stays centered")
    func tallSource() throws {
        let preview = try makePreview(size: CGSize(width: 1080, height: 2400))
        let layout = ReframingLayout(mode: .compare, preview: preview)
        let first = layout.frames(at: .zero, in: bounds, spacing: 8)
        let last = layout.frames(at: time(1000), in: bounds, spacing: 8)
        let center = try #require(first.center)

        #expect(first.player.minX == 0)
        #expect(last.player.minY < first.player.minY)
        #expect(abs(center.midY - pane.height / 2) < 0.000001)
        #expect(center.minY < 0)
        #expect(last.center == center)
    }

    @Test("A height limit keeps both panes at 9:16")
    func constrainedHeight() throws {
        let layout = ReframingLayout(mode: .compare, preview: try makePreview())
        let limit = CGSize(width: 650, height: 160)
        let frames = layout.frames(at: .zero, in: limit, spacing: 8)
        #expect(frames.pane == CGSize(width: 90, height: 160))
        #expect(frames.center?.size == frames.player.size)
    }

    @Test("Invalid or insufficient space cannot create negative frames")
    func emptyLayout() throws {
        let layout = ReframingLayout(mode: .compare, preview: try makePreview())
        let sizes = [
            CGSize.zero,
            CGSize(width: 8, height: 100),
            CGSize(width: 60, height: -1),
            CGSize(width: CGFloat.nan, height: 50),
        ]
        for size in sizes {
            let frames = layout.frames(at: .zero, in: size, spacing: 8)
            #expect(frames.pane == .zero)
            #expect(frames.player == .zero)
            #expect(frames.center == nil)
        }
    }

    // MARK: - Fixtures

    private func makePreview(
        size: CGSize = CGSize(width: 1920, height: 1080),
        transform: CGAffineTransform = .identity
    ) throws -> ReframingPreview {
        let video = ImportedVideo(
            source: .sample(URL(fileURLWithPath: "/unused.mp4")),
            duration: time(2500),
            naturalSize: size,
            preferredTransform: transform,
            nominalFrameRate: 25
        )
        let first = CGRect(x: 0.05, y: 0.05, width: 0.08, height: 0.08)
        let last = CGRect(x: 0.85, y: 0.85, width: 0.08, height: 0.08)
        let selection = try #require(SubjectSelection(normalizedRect: first, frameTime: time(250)))
        let initial = try #require(
            TrackingSample(frameTime: time(250), normalizedRect: first, confidence: 0.9)
        )
        let lastSample = try #require(
            TrackingSample(frameTime: time(1000), normalizedRect: last, confidence: 0.9)
        )
        let track = try #require(SubjectTrack(selection: selection, samples: [initial, lastSample]))
        let tracking = TrackingTimeline(track: track, end: time(1250), endReason: .subjectLost)
        return try #require(
            ReframingPreview(tracking: tracking, video: video, videoTrackEnd: time(2000))
        )
    }

    private func time(_ tick: Int) -> CMTime {
        CMTime(value: Int64(tick), timescale: 1000)
    }
}
