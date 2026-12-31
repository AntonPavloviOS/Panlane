//
//  VideoExportQuality.swift
//  Panlane
//
//  Created by Anton on 12/27/26.
//

import CoreGraphics

nonisolated enum VideoExportQuality: CaseIterable, Hashable, Sendable {

    // MARK: - Cases

    case automatic
    case hd720
    case fullHD
    case ultraHD

    // MARK: - Methods

    /// Fit whole pairs of the reduced ratio so both dimensions are even.
    /// The display size already includes the source track's orientation.
    func renderSize(
        for displaySize: CGSize,
        aspectRatio: ReframingAspectRatio = .nineBySixteen
    ) -> CGSize? {
        guard displaySize.width.isFinite, displaySize.height.isFinite,
              displaySize.width > 0, displaySize.height > 0 else {
            return nil
        }

        switch self {
        case .automatic:
            let unit = aspectRatio.size
            let columns = min(displaySize.width, 2160) / (2 * unit.width)
            let rows = displaySize.height / (2 * unit.height)
            let pairs = min(columns, rows).rounded(.down)
            guard pairs >= 1 else { return nil }
            return CGSize(width: pairs * 2 * unit.width, height: pairs * 2 * unit.height)
        case .hd720:
            return aspectRatio.dimensions(forWidth: 720)
        case .fullHD:
            return aspectRatio.dimensions(forWidth: 1080)
        case .ultraHD:
            return aspectRatio.dimensions(forWidth: 2160)
        }
    }

    func requiresUpscaling(
        for displaySize: CGSize,
        aspectRatio: ReframingAspectRatio = .nineBySixteen
    ) -> Bool {
        guard let size = renderSize(for: displaySize, aspectRatio: aspectRatio) else { return false }
        return size.width > displaySize.width || size.height > displaySize.height
    }
}
