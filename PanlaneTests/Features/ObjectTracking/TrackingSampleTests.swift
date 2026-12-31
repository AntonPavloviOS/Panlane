//
//  TrackingSampleTests.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Tracking sample")
struct TrackingSampleTests {

    // MARK: - Tests

    @Test("Preserves valid sample properties")
    func preservesValidProperties() throws {
        let frameTime = CMTime(value: 1001, timescale: 30000)
        let rect = CGRect(
            x: 0.25,
            y: 0.125,
            width: 0.5,
            height: 0.25
        )

        let sample = try #require(
            TrackingSample(
                frameTime: frameTime,
                normalizedRect: rect,
                confidence: 0.85
            )
        )

        #expect(sample.frameTime == frameTime)
        #expect(sample.normalizedRect == rect)
        #expect(sample.confidence == 0.85)
    }

    @Test(
        "Accepts confidence boundary values",
        arguments: [Float.zero, 1]
    )
    func acceptsConfidenceBoundaries(
        confidence: Float
    ) {
        let sample = makeSample(confidence: confidence)

        #expect(sample != nil)
    }

    @Test(
        "Rejects invalid confidence values",
        arguments: [
            Float(-0.01),
            1.01,
            .nan,
            .infinity,
            -.infinity,
        ]
    )
    func rejectsInvalidConfidence(
        confidence: Float
    ) {
        let sample = makeSample(confidence: confidence)

        #expect(sample == nil)
    }

    @Test(
        "Rejects invalid frame times",
        arguments: [
            CMTime.invalid,
            .indefinite,
            .positiveInfinity,
            .negativeInfinity,
            CMTime(value: -1, timescale: 30),
        ]
    )
    func rejectsInvalidFrameTime(
        frameTime: CMTime
    ) {
        let sample = makeSample(frameTime: frameTime)

        #expect(sample == nil)
    }

    @Test(
        "Rejects rectangles outside video bounds",
        arguments: [
            CGRect(x: -0.1, y: 0, width: 0.5, height: 0.5),
            CGRect(x: 0, y: -0.1, width: 0.5, height: 0.5),
            CGRect(x: 0.8, y: 0, width: 0.5, height: 0.5),
            CGRect(x: 0, y: 0.8, width: 0.5, height: 0.5),
        ]
    )
    func rejectsOutOfBoundsRectangles(
        rect: CGRect
    ) {
        let sample = makeSample(normalizedRect: rect)

        #expect(sample == nil)
    }

    @Test(
        "Rejects rectangles with invalid dimensions",
        arguments: [
            CGRect.zero,
            CGRect(x: 0, y: 0, width: 0, height: 0.5),
            CGRect(x: 0, y: 0, width: 0.5, height: 0),
            CGRect(x: 0.5, y: 0, width: -0.25, height: 0.5),
            CGRect(x: 0, y: 0.5, width: 0.5, height: -0.25),
        ]
    )
    func rejectsInvalidDimensions(
        rect: CGRect
    ) {
        let sample = makeSample(normalizedRect: rect)

        #expect(sample == nil)
    }

    @Test("Accepts a full-frame rectangle at time zero")
    func acceptsFullFrameAtTimeZero() {
        let sample = makeSample(
            frameTime: .zero,
            normalizedRect: CGRect(
                x: 0,
                y: 0,
                width: 1,
                height: 1
            )
        )

        #expect(sample != nil)
    }

    // MARK: - Private Methods

    private func makeSample(
        frameTime: CMTime = .zero,
        normalizedRect: CGRect = CGRect(
            x: 0.25,
            y: 0.25,
            width: 0.5,
            height: 0.5
        ),
        confidence: Float = 0.9
    ) -> TrackingSample? {
        TrackingSample(
            frameTime: frameTime,
            normalizedRect: normalizedRect,
            confidence: confidence
        )
    }
}
