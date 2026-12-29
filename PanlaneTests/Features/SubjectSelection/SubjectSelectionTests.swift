//
//  SubjectSelectionTests.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Subject Selection")
struct SubjectSelectionTests {

    // MARK: - Properties

    private let initialRect = CGRect(
        x: 0.25,
        y: 0.25,
        width: 0.5,
        height: 0.5
    )

    private let minimumSize = CGSize(
        width: 0.125,
        height: 0.125
    )

    private let frameTime = CMTime(
        value: 3,
        timescale: 2
    )

    // MARK: - Initialization

    @Test("Invalid selections are rejected")
    func invalidSelections() {
        let outsideVideo = CGRect(
            x: 0.8,
            y: 0.2,
            width: 0.5,
            height: 0.5
        )

        #expect(
            SubjectSelection(
                normalizedRect: .zero,
                frameTime: frameTime
            ) == nil
        )

        #expect(
            SubjectSelection(
                normalizedRect: outsideVideo,
                frameTime: frameTime
            ) == nil
        )

        #expect(
            SubjectSelection(
                normalizedRect: initialRect,
                frameTime: .invalid
            ) == nil
        )

        #expect(
            SubjectSelection(
                normalizedRect: initialRect,
                frameTime: CMTime(value: -1, timescale: 1)
            ) == nil
        )
    }

    // MARK: - Movement

    @Test("Movement stays within video bounds")
    func movementBounds() throws {
        let selection = try makeSelection()

        let topRight = selection.moved(
            by: CGSize(width: 2, height: -2)
        )

        let bottomLeft = selection.moved(
            by: CGSize(width: -2, height: 2)
        )

        #expect(
            topRight.normalizedRect.origin ==
                CGPoint(x: 0.5, y: 0)
        )

        #expect(
            bottomLeft.normalizedRect.origin ==
                CGPoint(x: 0, y: 0.5)
        )

        #expect(topRight.normalizedRect.size == initialRect.size)
        #expect(bottomLeft.normalizedRect.size == initialRect.size)

        #expect(topRight.frameTime == frameTime)
        #expect(bottomLeft.frameTime == frameTime)
    }

    // MARK: - Corner Resizing

    @Test(
        "Resizing preserves the opposite corner",
        arguments: SubjectSelection.Corner.allCases
    )
    func resizeCorner(
        _ corner: SubjectSelection.Corner
    ) throws {
        let selection = try makeSelection()

        let result = selection.resized(
            from: corner,
            by: CGSize(width: 0.125, height: -0.25),
            minimumSize: minimumSize
        )

        let expected: CGRect

        switch corner {
        case .topLeft:
            expected = CGRect(
                x: 0.375,
                y: 0,
                width: 0.375,
                height: 0.75
            )

        case .topRight:
            expected = CGRect(
                x: 0.25,
                y: 0,
                width: 0.625,
                height: 0.75
            )

        case .bottomLeft:
            expected = CGRect(
                x: 0.375,
                y: 0.25,
                width: 0.375,
                height: 0.25
            )

        case .bottomRight:
            expected = CGRect(
                x: 0.25,
                y: 0.25,
                width: 0.625,
                height: 0.25
            )
        }

        #expect(result.normalizedRect == expected)
        #expect(result.frameTime == frameTime)
    }

    // MARK: - Minimum Size

    @Test("Selection cannot shrink below the minimum size")
    func minimumSelectionSize() throws {
        let selection = try makeSelection()

        let result = selection.resized(
            from: .topLeft,
            by: CGSize(width: 2, height: 2),
            minimumSize: minimumSize
        )

        #expect(result.normalizedRect.size == minimumSize)
        #expect(result.normalizedRect.maxX == initialRect.maxX)
        #expect(result.normalizedRect.maxY == initialRect.maxY)
    }

    // MARK: - Maximum Size

    @Test("Resizing cannot exceed video bounds")
    func maximumSelectionSize() throws {
        let selection = try makeSelection()

        let result = selection.resized(
            from: .bottomRight,
            by: CGSize(width: 2, height: 2),
            minimumSize: minimumSize
        )

        let expected = CGRect(
            x: 0.25,
            y: 0.25,
            width: 0.75,
            height: 0.75
        )

        #expect(result.normalizedRect == expected)
    }

    // MARK: - Layout Changes

    @Test("A larger minimum size does not cause a sudden resize")
    func largerMinimumSize() throws {
        let selection = try makeSelection()

        let result = selection.resized(
            from: .bottomRight,
            by: CGSize(width: -1, height: -1),
            minimumSize: CGSize(width: 0.75, height: 0.75)
        )

        #expect(result == selection)
    }

    // MARK: - Invalid Input

    @Test("Invalid gesture values preserve the selection")
    func invalidGestureValues() throws {
        let selection = try makeSelection()

        let moved = selection.moved(
            by: CGSize(width: CGFloat.nan, height: 0)
        )

        let resized = selection.resized(
            from: .bottomRight,
            by: CGSize(width: CGFloat.infinity, height: 0),
            minimumSize: minimumSize
        )

        #expect(moved == selection)
        #expect(resized == selection)
    }

    // MARK: - Helpers

    private func makeSelection() throws -> SubjectSelection {
        try #require(
            SubjectSelection(
                normalizedRect: initialRect,
                frameTime: frameTime
            )
        )
    }
}
