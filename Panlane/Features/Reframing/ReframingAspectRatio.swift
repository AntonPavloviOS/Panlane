//
//  ReframingAspectRatio.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics

/// Reduced integer proportions, independent of the source orientation and export resolution.
nonisolated enum ReframingAspectRatio: CaseIterable, Hashable, Sendable {

    // MARK: - Cases

    case nineBySixteen
    case fourByFive
    case square

    // MARK: - Computed Properties

    var size: CGSize {
        switch self {
        case .nineBySixteen: CGSize(width: 9, height: 16)
        case .fourByFive: CGSize(width: 4, height: 5)
        case .square: CGSize(width: 1, height: 1)
        }
    }

    var label: String {
        "\(Int(size.width)):\(Int(size.height))"
    }

    // MARK: - Methods

    func matches(_ dimensions: CGSize) -> Bool {
        dimensions.width * size.height == dimensions.height * size.width
    }

    func dimensions(forWidth width: CGFloat) -> CGSize {
        CGSize(width: width, height: width * size.height / size.width)
    }
}
