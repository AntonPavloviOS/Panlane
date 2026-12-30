//
//  SampleVideoTests.swift
//  Panlane
//
//  Created by Anton on 12/27/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

@Suite("Built-in sample video")
struct SampleVideoTests {

    // MARK: - Computed Properties

    private var oneFrameVideo: ImportedVideo {
        ImportedVideo(
            source: .sample(URL(fileURLWithPath: "/unused.mp4")),
            duration: CMTime(value: 1, timescale: 30),
            naturalSize: CGSize(width: 160, height: 90),
            preferredTransform: .identity,
            nominalFrameRate: 30
        )
    }

    // MARK: - Tests

    @Test("The app bundle contains a playable sample and a box for every video frame")
    func bundledSample() async throws {
        let sample = try await SampleVideo.load()
        let video = sample.video
        let tracking = sample.tracking
        let frameRate: Int32 = 60
        let context = ReframingLayout.Context(source: video.source)

        #expect(context == .demo)
        #expect(video.url.lastPathComponent == "PanlaneDrive.mp4")
        #expect(video.displaySize == CGSize(width: 1920, height: 1080))
        #expect(video.duration == CMTime(value: 9, timescale: 1))
        #expect(abs(video.nominalFrameRate - Float(frameRate)) < 0.01)
        #expect(tracking.start == .zero)
        #expect(tracking.end == video.duration)
        #expect(tracking.endReason == .videoEnd)
        #expect(tracking.track.samples.count == 9 * Int(frameRate))
        #expect(tracking.rect(at: .zero) == tracking.track.selection.normalizedRect)
        #expect(tracking.rect(at: tracking.end) == nil)

        for (index, sample) in tracking.track.samples.enumerated() {
            #expect(sample.frameTime == CMTime(value: Int64(index), timescale: frameRate))
        }
    }

    @Test("The car leaves both sides of Center Crop but stays inside Auto Reframe")
    func comparison() async throws {
        let sample = try await SampleVideo.load()
        let preview = try await ReframingPreview.prepare(
            tracking: sample.tracking,
            video: sample.video
        )
        let context = ReframingLayout.Context(source: sample.video.source)
        let layout = context.layout(for: nil, preview: preview)
        #expect(layout.mode == .compare)
        #expect(!context.canExport(layout))

        let bounds = CGSize(width: 368, height: 320)
        var missedLeft = false
        var missedRight = false

        for observation in sample.tracking.track.samples {
            let frames = layout.frames(at: observation.frameTime, in: bounds, spacing: 8)
            let fixed = try #require(frames.center)
            let rect = observation.normalizedRect
            let left = frames.player.minX + rect.minX * frames.player.width
            let right = frames.player.minX + rect.maxX * frames.player.width

            #expect(left >= 0)
            #expect(right <= frames.pane.width)
            #expect(frames.player.minY + rect.minY * frames.player.height >= 0)
            #expect(frames.player.minY + rect.maxY * frames.player.height <= frames.pane.height)

            if fixed.minX + rect.maxX * fixed.width < 0 {
                missedLeft = true
            }
            if fixed.minX + rect.minX * fixed.width > frames.pane.width {
                missedRight = true
            }
        }
        #expect(missedLeft)
        #expect(missedRight)
    }

    @Test("An unrelated bundle fails without falling back to Photos")
    func missingResource() async {
        let bundle = Bundle(for: NSString.self)
        await #expect(throws: VideoImportError.sampleVideoNotFound) {
            try await SampleVideo.load(in: bundle)
        }
    }

    @Test("Reject inconsistent dimensions, timescales and frame counts")
    func metadataMismatch() {
        let box = SampleVideoTrack.Box(x: 30, y: 30, width: 40, height: 30)
        let candidates = [
            SampleVideoTrack(width: 160, height: 90, frameRate: 0, frames: [box]),
            SampleVideoTrack(width: 160, height: 90, frameRate: 24, frames: [box]),
            SampleVideoTrack(width: 90, height: 160, frameRate: 30, frames: [box]),
            SampleVideoTrack(width: 160, height: 90, frameRate: 30, frames: []),
            SampleVideoTrack(width: 160, height: 90, frameRate: 30, frames: [box, box]),
        ]

        for candidate in candidates {
            #expect(throws: ObjectTrackingError.invalidTimeline) {
                try candidate.timeline(for: oneFrameVideo)
            }
        }
    }

    @Test("Reject a box that falls outside the rendered frame")
    func invalidBox() {
        let track = SampleVideoTrack(
            width: 160,
            height: 90,
            frameRate: 30,
            frames: [.init(x: 130, y: 30, width: 40, height: 30)]
        )
        #expect(throws: ObjectTrackingError.invalidTimeline) {
            try track.timeline(for: oneFrameVideo)
        }
    }
}
