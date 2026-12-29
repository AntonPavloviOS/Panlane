//
//  PipelineInterval.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import Foundation
import os

/// One interval per operation. Only static stage names appear in Instruments.
nonisolated struct PipelineInterval {

    // MARK: - Static Properties

    private static let signposter = OSSignposter(
        subsystem: Bundle.main.bundleIdentifier ?? "Panlane",
        category: "PanlanePipeline"
    )

    // MARK: - Private Properties

    private let name: StaticString
    private let state: OSSignpostIntervalState

    // MARK: - Initialization

    init?(_ name: StaticString) {
        let signposter = Self.signposter
        guard signposter.isEnabled else { return nil }
        self.name = name
        state = signposter.beginInterval(name, id: signposter.makeSignpostID())
    }

    // MARK: - Methods

    func end() {
        Self.signposter.endInterval(name, state)
    }
}
