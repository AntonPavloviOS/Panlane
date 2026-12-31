//
//  RecoveryFixture.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

// The video ends at 8 s. The ninth second contains only audio.
nonisolated enum RecoveryFixture {

    // MARK: - Static Properties

    static let videoEnd = time(8000)
    static let video = ImportedVideo(
        source: .sample(URL(fileURLWithPath: "/recovery.mp4")),
        duration: time(9000),
        naturalSize: CGSize(width: 1920, height: 1080),
        preferredTransform: .identity,
        nominalFrameRate: 25
    )

    // MARK: - Methods

    static func time(_ milliseconds: Int64) -> CMTime {
        CMTime(value: milliseconds, timescale: 1000)
    }

    static func selection(_ start: Int64, center: CGFloat) throws -> SubjectSelection {
        try #require(
            SubjectSelection(
                normalizedRect: CGRect(x: center - 0.05, y: 0.4, width: 0.1, height: 0.2),
                frameTime: time(start)
            )
        )
    }

    static func pass(
        from start: Int64,
        until end: Int64,
        center: CGFloat,
        reason: TrackingTimeline.EndReason = .subjectLost
    ) throws -> TrackingTimeline {
        let selected = try selection(start, center: center)
        let samples = try stride(from: start + 40, to: end, by: 40).map { tick in
            try #require(
                TrackingSample(
                    frameTime: time(tick),
                    normalizedRect: selected.normalizedRect,
                    confidence: 0.9
                )
            )
        }
        let track = try #require(SubjectTrack(selection: selected, samples: samples))
        return TrackingTimeline(track: track, end: time(end), endReason: reason)
    }
}
