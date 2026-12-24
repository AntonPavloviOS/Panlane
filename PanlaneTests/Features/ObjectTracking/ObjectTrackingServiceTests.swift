//
//  ObjectTrackingServiceTests.swift.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

@Suite("Object tracking")
struct ObjectTrackingServiceTests {

    private nonisolated static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    @Test(
        "Follows the marker from the start and midpoint",
        .disabled(
            if: ObjectTrackingServiceTests.isSimulator,
            "Vision tracking crashes on Simulator. Run on a physical device."
        ),
        .serialized,
        arguments: [0, 25]
    )
    func tracksMarker(startFrame: Int) async throws {
        let video = try await VideoImportService().importSample(
            named: "TrackingMarker",
            withExtension: "mp4",
            in: Bundle(for: TrackingBundleToken.self)
        )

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

        let track = try await ObjectTrackingService().trackForward(
            in: video,
            from: selection
        )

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
        #expect(last.frameTime < video.duration)

        #expect(abs(first.normalizedRect.midX - rect.midX) < 0.07)
        #expect(abs(last.normalizedRect.midX - 0.7875) < 0.07)
        #expect(abs(last.normalizedRect.midY - 0.30) < 0.07)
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
