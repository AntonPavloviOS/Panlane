//
//  VisionObservationMapperTests.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import Testing
import Vision

@testable import Panlane

@Suite("Vision observation mapping")
struct VisionObservationMapperTests {

    @Test("Converts a subject selection to Vision coordinates")
    func convertsSelectionToVisionCoordinates() throws {
        let selection = try #require(
            SubjectSelection(
                normalizedRect: CGRect(
                    x: 0.25,
                    y: 0.125,
                    width: 0.375,
                    height: 0.25
                ),
                frameTime: .zero
            )
        )

        let observation = VisionObservationMapper.initialObservation(
            for: selection
        )

        let expectedRect = CGRect(
            x: 0.25,
            y: 0.625,
            width: 0.375,
            height: 0.25
        )

        #expect(observation.boundingBox.cgRect == expectedRect)
    }

    @Test("Converts a Vision observation to video coordinates")
    func convertsObservationToVideoCoordinates() {
        let observation = DetectedObjectObservation(
            boundingBox: NormalizedRect(
                normalizedRect: CGRect(
                    x: 0.125,
                    y: 0,
                    width: 0.25,
                    height: 0.125
                )
            )
        )

        let rect = VisionObservationMapper.normalizedVideoRect(
            from: observation
        )

        let expectedRect = CGRect(
            x: 0.125,
            y: 0.875,
            width: 0.25,
            height: 0.125
        )

        #expect(rect == expectedRect)
    }

    @Test(
        "Preserves the original rectangle after a round trip",
        arguments: [
            CGRect(x: 0, y: 0, width: 1, height: 1),
            CGRect(x: 0, y: 0, width: 0.25, height: 0.125),
            CGRect(x: 0.75, y: 0.5, width: 0.25, height: 0.5),
        ]
    )
    func preservesRectangleAfterRoundTrip(
        rect: CGRect
    ) throws {
        let selection = try #require(
            SubjectSelection(
                normalizedRect: rect,
                frameTime: .zero
            )
        )

        let observation = VisionObservationMapper.initialObservation(
            for: selection
        )

        let result = VisionObservationMapper.normalizedVideoRect(
            from: observation
        )

        #expect(result == rect)
    }
}
