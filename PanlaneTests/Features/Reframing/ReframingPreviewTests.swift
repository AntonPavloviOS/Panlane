//
//  ReframingPreviewTests.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

@Suite("Reframing preview")
struct ReframingPreviewTests {

    // MARK: - Private Properties

    private let viewport = CGSize(width: 180, height: 320)

    // MARK: - Tests

    @Test("Fills the vertical viewport at both source edges", arguments: [0.1, 0.5, 0.9])
    func landscape(center: Double) async throws {
        let tracking = try makeTracking(startX: CGFloat(center))
        let preview = try await ReframingPreview.prepare(tracking: tracking, video: makeVideo())
        let frame = preview.playerFrame(at: tracking.start, in: viewport)

        #expect(abs(frame.width - viewport.height * 16 / 9) < 0.000001)
        #expect(frame.height == viewport.height)
        #expect(frame.minY == 0)
        #expect(frame.minX <= 0 && frame.maxX >= viewport.width - 0.000001)

        if center < 0.5 {
            #expect(frame.minX == 0)
        } else if center > 0.5 {
            #expect(abs(frame.maxX - viewport.width) < 0.000001)
        } else {
            #expect(abs(frame.midX - viewport.width / 2) < 0.000001)
        }
    }

    @Test("Uses the displayed orientation of a rotated 9:16 video")
    func rotatedVideo() async throws {
        let video = makeVideo(
            transform: CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: 1080, ty: 0)
        )
        let tracking = try makeTracking()
        let preview = try await ReframingPreview.prepare(tracking: tracking, video: video)

        for tick in [0, 250, 650, 1500, 2000] {
            let frame = preview.playerFrame(at: time(tick), in: viewport)
            #expect(frame == CGRect(origin: .zero, size: viewport))
        }
    }

    @Test("Only the vertical axis travels on a taller source")
    func tallVideo() async throws {
        let tracking = try makeTracking()
        let video = makeVideo(size: CGSize(width: 2160, height: 4096))
        let preview = try await ReframingPreview.prepare(tracking: tracking, video: video)
        let first = preview.playerFrame(at: tracking.start, in: viewport)
        let last = preview.playerFrame(at: time(1000), in: viewport)

        #expect(first.minX == 0 && first.width == viewport.width)
        #expect(first.minY == 0)
        #expect(last.minY < first.minY && last.minX == first.minX)
        #expect(abs(last.maxY - viewport.height) < 0.000001)
    }

    @Test("Holds the first and last positions and reproduces a crop after seeking")
    func playbackBounds() async throws {
        let tracking = try makeTracking()
        let preview = try await ReframingPreview.prepare(tracking: tracking, video: makeVideo())
        let first = preview.playerFrame(at: tracking.start, in: viewport)
        let middle = preview.playerFrame(at: time(625), in: viewport)
        let last = preview.playerFrame(at: time(1000), in: viewport)

        #expect(last.minX < middle.minX && middle.minX < first.minX)
        #expect(preview.playerFrame(at: tracking.end, in: viewport) == last)
        #expect(!preview.isPastVideo(at: tracking.end))
        #expect(preview.playerFrame(at: .zero, in: viewport) == first)
        #expect(preview.playerFrame(at: time(625), in: viewport) == middle)
        #expect(preview.playerFrame(at: .invalid, in: viewport) == first)
    }

    @Test("A partial track freezes its crop and stops at the real video end")
    func partialTrack() async throws {
        let marker = try await VideoImportService().importSample(
            named: "TrackingMarker",
            withExtension: "mp4",
            in: Bundle(for: ReframingBundleToken.self)
        )
        let video = ImportedVideo(
            source: marker.source,
            duration: time(3000),
            naturalSize: marker.naturalSize,
            preferredTransform: marker.preferredTransform,
            nominalFrameRate: marker.nominalFrameRate
        )
        let tracking = try makeTracking(reason: .subjectLost)
        let preview = try await ReframingPreview.prepare(tracking: tracking, video: video)
        let held = preview.playerFrame(at: time(1000), in: viewport)

        #expect(tracking.rect(at: tracking.end) == nil)
        #expect(preview.playerFrame(at: tracking.end, in: viewport) == held)
        #expect(preview.playerFrame(at: time(1999), in: viewport) == held)
        #expect(!preview.isPastVideo(at: time(1999)))
        #expect(preview.isPastVideo(at: marker.duration))
        #expect(preview.isPastVideo(at: time(2500)))
        #expect(!preview.isPastVideo(at: .invalid))
    }

    @Test("A complete track can end before its audio without reloading the asset")
    func trailingMedia() async throws {
        let tracking = try makeTracking()
        let video = makeVideo(duration: time(3000))
        let preview = try await ReframingPreview.prepare(tracking: tracking, video: video)

        #expect(!preview.isPastVideo(at: time(1999)))
        #expect(preview.isPastVideo(at: time(2000)))
        #expect(preview.isPastVideo(at: time(2999)))
    }

    @Test("Rejects inconsistent bounds and ignores empty layouts")
    func invalidInputs() async throws {
        let tracking = try makeTracking()
        let video = makeVideo()
        let preview = try await ReframingPreview.prepare(tracking: tracking, video: video)

        #expect(preview.playerFrame(at: .zero, in: .zero) == .zero)
        #expect(preview.playerFrame(at: .zero, in: CGSize(width: -1, height: 1)) == .zero)

        for end in [CMTime.invalid, time(500), time(2001)] {
            let invalid = ReframingPreview(tracking: tracking, video: video, videoTrackEnd: end)
            #expect(invalid == nil)
        }

        let shortVideo = makeVideo(duration: time(500))
        await #expect(throws: ObjectTrackingError.invalidTimeline) {
            try await ReframingPreview.prepare(tracking: tracking, video: shortVideo)
        }
    }

    // MARK: - Helpers

    private func makeTracking(
        startX: CGFloat = 0.3,
        reason: TrackingTimeline.EndReason = .videoEnd
    ) throws -> TrackingTimeline {
        let first = CGRect(x: startX - 0.025, y: 0.1, width: 0.05, height: 0.05)
        let last = CGRect(x: 0.65, y: 0.85, width: 0.05, height: 0.05)
        let selection = try #require(
            SubjectSelection(normalizedRect: first, frameTime: time(250))
        )
        let initial = try #require(
            TrackingSample(frameTime: time(250), normalizedRect: first, confidence: 0.9)
        )
        let finalSample = try #require(
            TrackingSample(frameTime: time(1000), normalizedRect: last, confidence: 0.9)
        )
        let track = try #require(
            SubjectTrack(selection: selection, samples: [initial, finalSample])
        )

        return TrackingTimeline(
            track: track,
            end: time(reason == .subjectLost ? 1250 : 2000),
            endReason: reason
        )
    }

    private func makeVideo(
        duration: CMTime = CMTime(value: 2, timescale: 1),
        size: CGSize = CGSize(width: 1920, height: 1080),
        transform: CGAffineTransform = .identity
    ) -> ImportedVideo {
        ImportedVideo(
            source: .sample(URL(fileURLWithPath: "/unused.mp4")),
            duration: duration,
            naturalSize: size,
            preferredTransform: transform,
            nominalFrameRate: 25
        )
    }

    private func time(_ milliseconds: Int) -> CMTime {
        CMTime(value: Int64(milliseconds), timescale: 1000)
    }
}

private final class ReframingBundleToken: NSObject {}
