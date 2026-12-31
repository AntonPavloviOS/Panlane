//
//  SubjectSelection.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import CoreGraphics
import CoreMedia

nonisolated struct SubjectSelection: Equatable, Sendable {

    // MARK: - Corner

    enum Corner: CaseIterable, Hashable, Sendable {
        case topLeft
        case topRight
        case bottomLeft
        case bottomRight
    }

    // MARK: - Properties

    let normalizedRect: CGRect
    let frameTime: CMTime

    // MARK: - Initialization

    init?(
        normalizedRect: CGRect,
        frameTime: CMTime
    ) {
        guard frameTime.isNumeric,
              frameTime >= .zero,
              normalizedRect.origin.x >= 0,
              normalizedRect.origin.y >= 0,
              normalizedRect.size.width > 0,
              normalizedRect.size.height > 0,
              normalizedRect.maxX <= 1,
              normalizedRect.maxY <= 1 else {
            return nil
        }

        self.normalizedRect = normalizedRect
        self.frameTime = frameTime
    }

    // MARK: - Timing

    func anchored(from start: CMTime, to end: CMTime) -> Self? {
        guard start.isNumeric, end.isNumeric, start < end, frameTime < end else { return nil }

        let finest: CMTimeScale = 120_000
        let scale = end.timescale >= finest
            ? end.timescale
            : end.timescale * ((finest - 1 + end.timescale) / end.timescale)

        let time = frameTime.convertScale(scale, method: .roundTowardZero)
        return Self(normalizedRect: normalizedRect, frameTime: max(time, start))
    }

    // MARK: - Movement

    func moved(by translation: CGSize) -> Self {
        guard translation.width.isFinite,
              translation.height.isFinite else {
            return self
        }

        let rect = normalizedRect

        let x = min(
            max(rect.minX + translation.width, 0),
            1 - rect.width
        )

        let y = min(
            max(rect.minY + translation.height, 0),
            1 - rect.height
        )

        return replacingRect(
            CGRect(
                origin: CGPoint(x: x, y: y),
                size: rect.size
            )
        )
    }

    // MARK: - Resizing

    func resized(
        from corner: Corner,
        by translation: CGSize,
        minimumSize: CGSize
    ) -> Self {
        guard translation.width.isFinite,
              translation.height.isFinite,
              minimumSize.width.isFinite,
              minimumSize.height.isFinite,
              minimumSize.width > 0,
              minimumSize.height > 0 else {
            return self
        }

        let rect = normalizedRect

        let horizontal = Self.resizedAxis(
            origin: rect.minX,
            length: rect.width,
            delta: translation.width,
            movesStart: corner == .topLeft || corner == .bottomLeft,
            minimumLength: minimumSize.width
        )

        let vertical = Self.resizedAxis(
            origin: rect.minY,
            length: rect.height,
            delta: translation.height,
            movesStart: corner == .topLeft || corner == .topRight,
            minimumLength: minimumSize.height
        )

        return replacingRect(
            CGRect(
                x: horizontal.origin,
                y: vertical.origin,
                width: horizontal.length,
                height: vertical.length
            )
        )
    }

    // MARK: - Helpers

    private func replacingRect(_ rect: CGRect) -> Self {
        Self(
            normalizedRect: rect,
            frameTime: frameTime
        ) ?? self
    }

    private static func resizedAxis(
        origin: CGFloat,
        length: CGFloat,
        delta: CGFloat,
        movesStart: Bool,
        minimumLength: CGFloat
    ) -> (origin: CGFloat, length: CGFloat) {
        let anchor = movesStart ? origin + length : origin

        let maximum = movesStart ? anchor : 1 - anchor
        let minimum = min(minimumLength, length)

        let proposed = length + (movesStart ? -delta : delta)

        let newLength = min(
            max(proposed, minimum),
            maximum
        )

        guard newLength != length else {
            return (origin, length)
        }

        let newOrigin = movesStart
            ? anchor - newLength
            : anchor

        return (newOrigin, newLength)
    }
}
