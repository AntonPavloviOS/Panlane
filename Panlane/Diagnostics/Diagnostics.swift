//
//  Diagnostics.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import Foundation
import os

nonisolated enum Diagnostics {

    // MARK: - Static Properties

    static let subsystem = Bundle.main.bundleIdentifier ?? "Panlane"

    private static let logger = Logger(subsystem: subsystem, category: "PanlanePipeline")

    // MARK: - Methods

    static func record(_ error: any Error, during stage: String) {
        let error = error as NSError
        let cause = error.userInfo[NSUnderlyingErrorKey] as? NSError ?? error
        let codes = "\(error.domain) \(error.code), cause \(cause.domain) \(cause.code)"
        logger.error("\(stage, privacy: .public) failed: \(codes, privacy: .public)")
    }
}
