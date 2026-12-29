//
//  VideoCoordinateMapper.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import CoreGraphics

nonisolated struct VideoCoordinateMapper: Sendable {

    // MARK: - Properties

    let videoRect: CGRect

    // MARK: - Static Properties

    private static let unitRect = CGRect(
        x: 0,
        y: 0,
        width: 1,
        height: 1
    )

    // MARK: - Initialization

    init?(videoRect: CGRect) {
        guard Self.isValid(videoRect) else {
            return nil
        }

        self.videoRect = videoRect
    }

    // MARK: - Normalized Coordinates

    func normalizedPoint(from point: CGPoint) -> CGPoint? {
        guard point.x >= videoRect.minX,
              point.x <= videoRect.maxX,
              point.y >= videoRect.minY,
              point.y <= videoRect.maxY else {
            return nil
        }

        return CGPoint(
            x: point.x == videoRect.maxX
                ? 1
                : (point.x - videoRect.minX) / videoRect.width,
            y: point.y == videoRect.maxY
                ? 1
                : (point.y - videoRect.minY) / videoRect.height
        )
    }

    func normalizedRect(from rect: CGRect) -> CGRect? {
        guard Self.isValid(rect) else {
            return nil
        }

        let bottomRight = CGPoint(
            x: rect.maxX,
            y: rect.maxY
        )

        guard let start = normalizedPoint(from: rect.origin),
              let end = normalizedPoint(from: bottomRight) else {
            return nil
        }

        return CGRect(
            x: start.x,
            y: start.y,
            width: end.x - start.x,
            height: end.y - start.y
        )
    }

    func normalizedRect(
        centeredAt point: CGPoint,
        displaySize: CGSize
    ) -> CGRect? {
        guard let center = normalizedPoint(from: point),
              displaySize.width.isFinite,
              displaySize.height.isFinite,
              displaySize.width > 0,
              displaySize.height > 0 else {
            return nil
        }

        let width = min(displaySize.width / videoRect.width, 1)
        let height = min(displaySize.height / videoRect.height, 1)

        let x = min(
            max(center.x - width / 2, 0),
            1 - width
        )

        let y = min(
            max(center.y - height / 2, 0),
            1 - height
        )

        return CGRect(
            x: x,
            y: y,
            width: width,
            height: height
        )
    }

    // MARK: - Display Coordinates

    func displayRect(from normalizedRect: CGRect) -> CGRect? {
        guard Self.isValid(normalizedRect),
              Self.unitRect.contains(normalizedRect) else {
            return nil
        }

        return CGRect(
            x: videoRect.minX + normalizedRect.minX * videoRect.width,
            y: videoRect.minY + normalizedRect.minY * videoRect.height,
            width: normalizedRect.width * videoRect.width,
            height: normalizedRect.height * videoRect.height
        )
    }

    // MARK: - Validation

    private static func isValid(_ rect: CGRect) -> Bool {
        !rect.isNull &&
            !rect.isInfinite &&
            rect.origin.x.isFinite &&
            rect.origin.y.isFinite &&
            rect.size.width > 0 &&
            rect.size.height > 0 &&
            rect.maxX.isFinite &&
            rect.maxY.isFinite
    }
}
