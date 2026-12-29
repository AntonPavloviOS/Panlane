//
//  VideoOrientationMapper.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import ImageIO

nonisolated enum VideoOrientationMapper {

    // MARK: - Nested Types

    private enum Direction {
        // swiftlint:disable:next identifier_name
        case right, down, left, up
    }

    // MARK: - Methods

    static func orientation(
        for transform: CGAffineTransform
    ) -> CGImagePropertyOrientation? {
        // Track coordinates use a top-left origin. Translation doesn't change orientation.
        guard let x = direction(transform.a, transform.b),
              let y = direction(transform.c, transform.d) else {
            return nil
        }

        switch (x, y) {
        case (.right, .down): return .up
        case (.down, .left): return .right
        case (.left, .up): return .down
        case (.up, .right): return .left
        case (.left, .down): return .upMirrored
        case (.right, .up): return .downMirrored
        case (.down, .right): return .leftMirrored
        case (.up, .left): return .rightMirrored
        default: return nil
        }
    }

    // MARK: - Private Methods

    private static func direction(
        _ x: CGFloat,
        _ y: CGFloat
    ) -> Direction? {
        guard x.isFinite, y.isFinite, x != 0 || y != 0 else {
            return nil
        }

        let tolerance: CGFloat = 0.0001

        if abs(y) <= abs(x) * tolerance {
            return x > 0 ? .right : .left
        }

        if abs(x) <= abs(y) * tolerance {
            return y > 0 ? .down : .up
        }

        return nil
    }
}
