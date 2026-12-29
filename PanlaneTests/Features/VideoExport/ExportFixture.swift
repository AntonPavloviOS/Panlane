//
//  ExportFixture.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

nonisolated enum ExportFixture {

    static func time(_ frame: Int) -> CMTime {
        CMTime(value: Int64(frame), timescale: 25)
    }

    static func video(
        size: CGSize = CGSize(width: 640, height: 360),
        transform: CGAffineTransform = .identity,
        rate: Float = 25,
        frameCount: Int = 75
    ) -> ImportedVideo {
        ImportedVideo(
            source: .sample(URL(fileURLWithPath: "/unused.mp4")),
            duration: time(frameCount),
            naturalSize: size,
            preferredTransform: transform,
            nominalFrameRate: rate
        )
    }

    // Reproduce the bundled marker's path without invoking Vision in the export tests.
    static func preview(
        for video: ImportedVideo,
        first: Int = 0,
        last: Int = 49,
        aspectRatio: ReframingAspectRatio = .nineBySixteen
    ) throws -> ReframingPreview {
        let timeline = try tracking(first: first, last: last)
        return try #require(
            ReframingPreview(tracking: timeline, video: video, videoTrackEnd: time(50), aspectRatio: aspectRatio)
        )
    }

    static func tracking(first: Int, last: Int) throws -> TrackingTimeline {
        let samples = try (first ... last).map { frame in
            let rect = CGRect(
                x: CGFloat(64 + 8 * frame) / 640,
                y: 60.0 / 360,
                width: 96.0 / 640,
                height: 96.0 / 360
            )
            return try #require(
                TrackingSample(frameTime: time(frame), normalizedRect: rect, confidence: 0.95)
            )
        }
        let initial = try #require(samples.first)
        let selection = try #require(
            SubjectSelection(normalizedRect: initial.normalizedRect, frameTime: initial.frameTime)
        )
        let track = try #require(SubjectTrack(selection: selection, samples: samples))
        return TrackingTimeline(
            track: track,
            end: time(last + 1),
            endReason: last == 49 ? .videoEnd : .subjectLost
        )
    }
}
