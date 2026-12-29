//
//  ReframingGeometry.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreGraphics

/// The largest crop of the selected shape inside the display-oriented video.
nonisolated struct ReframingGeometry: Sendable {

    // MARK: - Properties

    let normalizedCropSize: CGSize

    // MARK: - Initialization

    init?(displaySize: CGSize, aspectRatio: ReframingAspectRatio = .nineBySixteen) {
        guard displaySize.width > 0, displaySize.height > 0 else {
            return nil
        }

        let sourceAspect = displaySize.width / displaySize.height
        guard sourceAspect.isFinite, sourceAspect > 0 else {
            return nil
        }

        let targetAspect = aspectRatio.size.width / aspectRatio.size.height
        normalizedCropSize = CGSize(
            width: min(1, targetAspect / sourceAspect),
            height: min(1, sourceAspect / targetAspect)
        )
    }

    // MARK: - Methods

    /// Both rectangles use normalized coordinates with a top-left origin.
    /// A missing observation has no target position.
    func normalizedCropRect(for subject: CGRect?) -> CGRect? {
        let bounds = CGRect(x: 0, y: 0, width: 1, height: 1)
        guard let subject,
              subject.size.width > 0, subject.size.height > 0,
              bounds.contains(subject) else {
            return nil
        }

        let size = normalizedCropSize
        let origin = CGPoint(
            x: min(max(0, subject.midX - size.width / 2), 1 - size.width),
            y: min(max(0, subject.midY - size.height / 2), 1 - size.height)
        )

        return CGRect(origin: origin, size: size)
    }
}
