//
//  SubjectSearch.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics
import CoreMedia

/// Confirm a consistent trajectory before seeding another Vision request.
nonisolated struct SubjectSearch: Sendable {

    // MARK: - Nested Types

    nonisolated struct Match: Sendable {
        let first: SubjectSelection
        let latest: SubjectSelection
    }

    // MARK: - Private Properties

    private var first: SubjectSelection?
    private var previous: SubjectSelection?
    private var count = 0

    // MARK: - Methods

    mutating func observe(_ rect: CGRect?, at time: CMTime) -> Match? {
        guard time.isNumeric, let rect,
              let candidate = SubjectSelection(normalizedRect: rect, frameTime: time) else {
            self = Self()
            return nil
        }

        if let previous, Self.isConsistent(candidate, with: previous) {
            count += 1
        } else {
            first = candidate
            count = 1
        }
        previous = candidate
        guard count >= 3, let first else { return nil }
        self = Self()
        return Match(first: first, latest: candidate)
    }

    // MARK: - Private Methods

    private static func isConsistent(_ next: SubjectSelection, with last: SubjectSelection) -> Bool {
        let elapsed = CMTimeSubtract(next.frameTime, last.frameTime).seconds
        let rect = next.normalizedRect
        let prior = last.normalizedRect
        let width = max(rect.width, prior.width)
        let height = max(rect.height, prior.height)
        return elapsed > 0 && elapsed <= 0.5 &&
            min(rect.width, prior.width) >= width * 0.65 &&
            min(rect.height, prior.height) >= height * 0.65 &&
            abs(rect.midX - prior.midX) <= width * 0.8 &&
            abs(rect.midY - prior.midY) <= height * 0.8
    }
}
