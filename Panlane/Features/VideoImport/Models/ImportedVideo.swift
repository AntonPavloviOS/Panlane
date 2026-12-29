//
//  ImportedVideo.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import CoreGraphics
import CoreMedia
import Foundation

nonisolated struct ImportedVideo: Sendable {

    // MARK: - Nested Types

    enum Source: Sendable {

        // MARK: - Cases

        case photoLibrary(TemporaryVideoFile)
        case sample(URL)

        // MARK: - Computed Properties

        var url: URL {
            switch self {
            case .photoLibrary(let file):
                file.url
            case .sample(let url):
                url
            }
        }
    }

    // MARK: - Properties

    let source: Source
    let duration: CMTime
    let naturalSize: CGSize
    let preferredTransform: CGAffineTransform
    let nominalFrameRate: Float

    // MARK: - Computed Properties

    var url: URL {
        source.url
    }

    var displaySize: CGSize {
        CGRect(origin: .zero, size: naturalSize)
            .applying(preferredTransform)
            .standardized
            .size
    }

    var isLandscape: Bool {
        displaySize.width > displaySize.height
    }
}
