//
//  AppLink.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import Foundation

nonisolated enum AppLink: String, CaseIterable, Sendable {

    // MARK: - Cases

    case privacyPolicy = "privacy"
    case support

    // MARK: - Static Properties

    private static let website = "https://antonpavlovios.github.io/Panlane"

    // MARK: - Computed Properties

    var url: URL {
        let address = "\(Self.website)/\(rawValue)/"
        guard let url = URL(string: address) else {
            preconditionFailure("Invalid link: \(address)")
        }
        return url
    }
}
