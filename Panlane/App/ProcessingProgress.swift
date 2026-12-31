//
//  ProcessingProgress.swift
//  Panlane
//
//  Created by Anton on 12/30/26.
//

/// Suppress duplicate percentages before hopping to the main actor.
nonisolated struct ProcessingProgress {

    // MARK: - Private Properties

    private var lastPercent = 0

    // MARK: - Methods

    mutating func update(_ fraction: Double) -> Double? {
        guard fraction.isFinite, fraction > 0 else { return nil }

        // Only the caller can confirm a successful result.
        let percent = min(99, Int(min(1, fraction) * 100))
        guard percent > lastPercent else { return nil }
        lastPercent = percent
        return Double(percent) / 100
    }
}
