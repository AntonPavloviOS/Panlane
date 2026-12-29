//
//  VideoCoordinateMapperTests.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import CoreGraphics
import Testing

@testable import Panlane

@Suite("Video Coordinate Mapper")
struct VideoCoordinateMapperTests {

    // MARK: - Private Properties

    private let landscapeRect = CGRect(
        x: 0,
        y: 210,
        width: 320,
        height: 180
    )

    private let portraitRect = CGRect(
        x: 70,
        y: 0,
        width: 180,
        height: 320
    )

    // MARK: - Initialization

    @Test("Invalid video dimensions are rejected")
    func invalidVideoDimensions() {
        #expect(VideoCoordinateMapper(videoRect: .zero) == nil)
        #expect(VideoCoordinateMapper(videoRect: .null) == nil)
        #expect(VideoCoordinateMapper(videoRect: .infinite) == nil)

        let negativeWidth = CGRect(
            x: 0,
            y: 0,
            width: -100,
            height: 200
        )

        #expect(VideoCoordinateMapper(videoRect: negativeWidth) == nil)
    }

    // MARK: - Landscape Video

    @Test("Landscape video center maps to normalized center")
    func landscapeCenter() throws {
        let mapper = try #require(
            VideoCoordinateMapper(videoRect: landscapeRect)
        )

        let point = mapper.normalizedPoint(
            from: CGPoint(x: 160, y: 300)
        )

        #expect(point == CGPoint(x: 0.5, y: 0.5))
    }

    @Test("Touches above and below landscape video are ignored")
    func landscapeLetterboxing() throws {
        let mapper = try #require(
            VideoCoordinateMapper(videoRect: landscapeRect)
        )

        let above = CGPoint(x: 160, y: 209)
        let below = CGPoint(x: 160, y: 391)

        #expect(mapper.normalizedPoint(from: above) == nil)
        #expect(mapper.normalizedPoint(from: below) == nil)
    }

    // MARK: - Portrait Video

    @Test("Portrait video center maps to normalized center")
    func portraitCenter() throws {
        let mapper = try #require(
            VideoCoordinateMapper(videoRect: portraitRect)
        )

        let point = mapper.normalizedPoint(
            from: CGPoint(x: 160, y: 160)
        )

        #expect(point == CGPoint(x: 0.5, y: 0.5))
    }

    @Test("Touches outside portrait video are ignored")
    func portraitPillarboxing() throws {
        let mapper = try #require(
            VideoCoordinateMapper(videoRect: portraitRect)
        )

        let left = CGPoint(x: 69, y: 160)
        let right = CGPoint(x: 251, y: 160)

        #expect(mapper.normalizedPoint(from: left) == nil)
        #expect(mapper.normalizedPoint(from: right) == nil)
    }

    // MARK: - Boundaries

    @Test("Video corners map to normalized boundaries")
    func videoCorners() throws {
        let mapper = try #require(
            VideoCoordinateMapper(videoRect: landscapeRect)
        )

        let topLeft = mapper.normalizedPoint(
            from: CGPoint(x: 0, y: 210)
        )

        let bottomRight = mapper.normalizedPoint(
            from: CGPoint(x: 320, y: 390)
        )

        #expect(topLeft == CGPoint.zero)
        #expect(bottomRight == CGPoint(x: 1, y: 1))
    }

    // MARK: - Rectangle Conversion

    @Test("Selection rectangle converts to normalized coordinates")
    func normalizedRectangle() throws {
        let mapper = try #require(
            VideoCoordinateMapper(videoRect: landscapeRect)
        )

        let selection = CGRect(
            x: 40,
            y: 255,
            width: 160,
            height: 45
        )

        let normalized = mapper.normalizedRect(from: selection)

        let expected = CGRect(
            x: 0.125,
            y: 0.25,
            width: 0.5,
            height: 0.25
        )

        #expect(normalized == expected)
    }

    @Test("Rectangle survives a round-trip conversion")
    func roundTripConversion() throws {
        let mapper = try #require(
            VideoCoordinateMapper(videoRect: landscapeRect)
        )

        let original = CGRect(
            x: 40,
            y: 255,
            width: 160,
            height: 45
        )

        let normalized = try #require(
            mapper.normalizedRect(from: original)
        )

        let restored = mapper.displayRect(from: normalized)

        #expect(restored == original)
    }

    @Test("Selection preserves its relative position after resizing")
    func selectionAfterResizing() throws {
        let mapper = try #require(
            VideoCoordinateMapper(
                videoRect: CGRect(
                    x: 20,
                    y: 30,
                    width: 640,
                    height: 360
                )
            )
        )

        let normalized = CGRect(
            x: 0.125,
            y: 0.25,
            width: 0.5,
            height: 0.25
        )

        let expected = CGRect(
            x: 100,
            y: 120,
            width: 320,
            height: 90
        )

        #expect(mapper.displayRect(from: normalized) == expected)
    }

    // MARK: - Invalid Input

    @Test("Invalid selection rectangles are rejected")
    func invalidSelections() throws {
        let mapper = try #require(
            VideoCoordinateMapper(videoRect: landscapeRect)
        )

        let outsideVideo = CGRect(
            x: 40,
            y: 200,
            width: 80,
            height: 40
        )

        let outsideUnitRect = CGRect(
            x: 0.8,
            y: 0.1,
            width: 0.3,
            height: 0.2
        )

        #expect(mapper.normalizedRect(from: .zero) == nil)
        #expect(mapper.normalizedRect(from: outsideVideo) == nil)
        #expect(mapper.displayRect(from: outsideUnitRect) == nil)
    }

    // MARK: - Selection Placement

    @Test("Selection is centered at the requested point")
    func centersSelectionAtRequestedPoint() throws {
        let mapper = try makePlacementMapper()

        let rect = mapper.normalizedRect(
            centeredAt: CGPoint(x: 200, y: 170),
            displaySize: CGSize(width: 80, height: 90)
        )

        #expect(rect == CGRect(
            x: 0.375,
            y: 0.25,
            width: 0.25,
            height: 0.5
        ))
    }

    @Test("Selection stays inside the top-left corner")
    func clampsSelectionToTopLeftCorner() throws {
        let mapper = try makePlacementMapper()

        let rect = mapper.normalizedRect(
            centeredAt: CGPoint(x: 41, y: 81),
            displaySize: CGSize(width: 80, height: 90)
        )

        #expect(rect == CGRect(
            x: 0,
            y: 0,
            width: 0.25,
            height: 0.5
        ))
    }

    @Test("Selection stays inside the bottom-right corner")
    func clampsSelectionToBottomRightCorner() throws {
        let mapper = try makePlacementMapper()

        let rect = mapper.normalizedRect(
            centeredAt: CGPoint(x: 359, y: 259),
            displaySize: CGSize(width: 80, height: 90)
        )

        #expect(rect == CGRect(
            x: 0.75,
            y: 0.5,
            width: 0.25,
            height: 0.5
        ))
    }

    @Test("Selection cannot exceed the video bounds")
    func limitsSelectionSizeToVideoBounds() throws {
        let mapper = try makePlacementMapper()

        let rect = mapper.normalizedRect(
            centeredAt: CGPoint(x: 200, y: 170),
            displaySize: CGSize(width: 640, height: 360)
        )

        #expect(rect == CGRect(
            x: 0,
            y: 0,
            width: 1,
            height: 1
        ))
    }

    @Test(
        "Selection outside the video is rejected",
        arguments: [
            CGPoint(x: 39, y: 170),
            CGPoint(x: 361, y: 170),
            CGPoint(x: 200, y: 79),
            CGPoint(x: 200, y: 261),
        ]
    )
    func rejectsSelectionOutsideVideo(
        point: CGPoint
    ) throws {
        let mapper = try makePlacementMapper()

        let rect = mapper.normalizedRect(
            centeredAt: point,
            displaySize: CGSize(width: 80, height: 90)
        )

        #expect(rect == nil)
    }

    // MARK: - Placement Helpers

    private func makePlacementMapper() throws -> VideoCoordinateMapper {
        try #require(
            VideoCoordinateMapper(
                videoRect: CGRect(
                    x: 40,
                    y: 80,
                    width: 320,
                    height: 180
                )
            )
        )
    }
}
