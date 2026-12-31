//
//  ObjectTrackingServiceTests.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

@Suite("Object tracking", .serialized)
struct ObjectTrackingServiceTests {

    // MARK: - Tests

    @Test(
        "Follows the marker from the start and midpoint",
        arguments: [0, 25], [false, true]
    )
    func tracksMarker(startFrame: Int, longerAsset: Bool) async throws {
        let marker = try await loadMarker()

        // Keep the real two-second track. Simulate a longer container.
        let video = longerAsset ? changingDuration(of: marker) : marker

        // The 96 x 96 marker starts at (64, 60)
        // and moves 8 pixels per frame.
        let rect = CGRect(
            x: CGFloat(64 + 8 * startFrame) / 640,
            y: 60.0 / 360,
            width: 96.0 / 640,
            height: 96.0 / 360
        )

        let time = CMTime(
            value: Int64(startFrame),
            timescale: 25
        )

        let selection = try #require(
            SubjectSelection(
                normalizedRect: rect,
                frameTime: time
            )
        )

        let timeline = try await ObjectTrackingService().trackForward(
            in: video,
            from: selection
        )

        #expect(timeline.end == marker.duration)
        #expect(timeline.endReason == .videoEnd)
        #expect(timeline.rect(at: CMTime(value: 49, timescale: 25)) != nil)
        #expect(timeline.rect(at: marker.duration) == nil)
        #expect(timeline.rect(at: CMTime(value: 5, timescale: 2)) == nil)

        let track = timeline.track
        let first = try #require(track.samples.first)
        let last = try #require(track.samples.last)

        #expect(track.selection == selection)
        #expect(first.frameTime >= time)

        #expect(
            first.frameTime < CMTime(
                value: Int64(startFrame + 5),
                timescale: 25
            )
        )

        #expect(last.frameTime >= CMTime(value: 47, timescale: 25))
        #expect(last.frameTime < timeline.end)

        #expect(abs(first.normalizedRect.midX - rect.midX) < 0.07)
        #expect(abs(last.normalizedRect.midX - 0.7875) < 0.07)
        #expect(abs(last.normalizedRect.midY - 0.30) < 0.07)

        // Check the box shown halfway through the tracked interval.
        let middleFrame = (startFrame + 49) / 2
        let middleTime = CMTime(value: Int64(middleFrame), timescale: 25)
        let box = try #require(timeline.rect(at: middleTime))
        let expectedX = CGFloat(64 + 8 * middleFrame + 48) / 640
        #expect(abs(box.midX - expectedX) < 0.07)
    }

    @Test("A video paused between two ticks of its clock can be tracked and exported")
    func pausedPlayer() async throws {
        let marker = try await loadMarker()
        let video = changingDuration(of: marker, to: CMTime(value: 1187, timescale: 600))

        let paused = CMTime(value: 523_456_789, timescale: 1_000_000_000)
        let rect = CGRect(x: 168.0 / 640, y: 60.0 / 360, width: 96.0 / 640, height: 96.0 / 360)
        let selection = try #require(SubjectSelection(normalizedRect: rect, frameTime: paused))

        let tracking = try await ObjectTrackingService().trackForward(in: video, from: selection)
        #expect(tracking.end == video.duration)
        #expect(tracking.start <= paused)
        #expect(tracking.rect(at: paused) != nil)

        let preview = try await ReframingPreview.prepare(tracking: tracking, video: video)
        let range = CMTimeRange(start: .zero, end: marker.duration)
        #expect(VideoExportPlan(video: video, preview: preview, trackRange: range) != nil)
    }

    @Test("Rejects a selection at the video track end inside a longer asset")
    func rejectsSelectionAfterLastFrame() async throws {
        let marker = try await loadMarker()
        let video = changingDuration(of: marker)
        let selection = try makeSelection(at: marker.duration)

        await #expect(throws: ObjectTrackingError.invalidSelectionTime) {
            try await ObjectTrackingService().trackForward(
                in: video,
                from: selection
            )
        }
    }

    @Test("A delayed video track uses its absolute end and preserves shorter requests")
    func delayedTrack() throws {
        let start = CMTime(value: 1, timescale: 1)
        let track = CMTimeRange(
            start: start,
            duration: CMTime(value: 2, timescale: 1)
        )
        let long = CMTimeRange(start: start, end: CMTime(value: 4, timescale: 1))
        let short = CMTimeRange(start: start, end: CMTime(value: 5, timescale: 2))

        let clipped = try VideoFrameReader.readingRange(requested: long, track: track)
        let unchanged = try VideoFrameReader.readingRange(requested: short, track: track)

        #expect(clipped.start == start)
        #expect(clipped.end == CMTime(value: 3, timescale: 1))
        #expect(unchanged == short)

        #expect(throws: VideoFrameReaderError.invalidTimeRange) {
            try VideoFrameReader.readingRange(
                requested: CMTimeRange(start: .zero, end: track.end),
                track: track
            )
        }
    }

    @Test("Rejects a selection at the end of the video")
    func rejectsEndTime() async throws {
        let video = makeVideo()
        let selection = try makeSelection(at: video.duration)

        await #expect(throws: ObjectTrackingError.invalidSelectionTime) {
            try await ObjectTrackingService().trackForward(
                in: video,
                from: selection
            )
        }
    }

    @Test("Rejects a transform that Vision cannot represent")
    func rejectsUnsupportedOrientation() async throws {
        let video = makeVideo(
            transform: CGAffineTransform(rotationAngle: .pi / 4)
        )

        let selection = try makeSelection(at: .zero)

        await #expect(throws: ObjectTrackingError.unsupportedOrientation) {
            try await ObjectTrackingService().trackForward(
                in: video,
                from: selection
            )
        }
    }

    // MARK: - Private Methods

    private func loadMarker() async throws -> ImportedVideo {
        try await VideoImportService().importSample(
            named: "TrackingMarker",
            withExtension: "mp4",
            in: Bundle(for: TrackingBundleToken.self)
        )
    }

    private func changingDuration(
        of marker: ImportedVideo,
        to duration: CMTime = CMTime(value: 3, timescale: 1)
    ) -> ImportedVideo {
        ImportedVideo(
            source: marker.source,
            duration: duration,
            naturalSize: marker.naturalSize,
            preferredTransform: marker.preferredTransform,
            nominalFrameRate: marker.nominalFrameRate
        )
    }

    private func makeSelection(
        at time: CMTime
    ) throws -> SubjectSelection {
        try #require(
            SubjectSelection(
                normalizedRect: CGRect(
                    x: 0.25,
                    y: 0.25,
                    width: 0.5,
                    height: 0.5
                ),
                frameTime: time
            )
        )
    }

    private func makeVideo(
        transform: CGAffineTransform = .identity
    ) -> ImportedVideo {
        ImportedVideo(
            source: .sample(URL(fileURLWithPath: "/unused.mp4")),
            duration: CMTime(value: 2, timescale: 1),
            naturalSize: CGSize(width: 640, height: 360),
            preferredTransform: transform,
            nominalFrameRate: 25
        )
    }
}

private final class TrackingBundleToken: NSObject {}
