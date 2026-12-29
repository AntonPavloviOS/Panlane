//
//  TrackingSample.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia

nonisolated struct TrackingSample: Equatable, Sendable {

    // MARK: - Properties

    let frameTime: CMTime
    let normalizedRect: CGRect
    let confidence: Float

    // MARK: - Initialization

    init?(
        frameTime: CMTime,
        normalizedRect: CGRect,
        confidence: Float
    ) {
        let bounds = CGRect(x: 0, y: 0, width: 1, height: 1)

        guard frameTime.isNumeric,
              frameTime >= .zero,
              normalizedRect.size.width > 0,
              normalizedRect.size.height > 0,
              bounds.contains(normalizedRect),
              confidence.isFinite,
              (0 ... 1).contains(confidence) else {
            return nil
        }

        self.frameTime = frameTime
        self.normalizedRect = normalizedRect
        self.confidence = confidence
    }
}
