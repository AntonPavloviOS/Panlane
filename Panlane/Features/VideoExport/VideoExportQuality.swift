//
//  VideoExportQuality.swift
//  Panlane
//
//  Created by Anton on 12/27/26.
//

import CoreGraphics

nonisolated enum VideoExportQuality: CaseIterable, Hashable, Sendable {
    case automatic
    case hd720
    case fullHD
    case ultraHD

    /// A 9:16 frame with even pixel dimensions consists of whole 18 × 32 units.
    /// Work in display orientation so a rotated landscape track can use its full height.
    func renderSize(for displaySize: CGSize) -> CGSize? {
        guard displaySize.width.isFinite, displaySize.height.isFinite,
              displaySize.width > 0, displaySize.height > 0 else {
            return nil
        }

        switch self {
        case .automatic:
            let units = min(displaySize.width / 18, displaySize.height / 32, 120).rounded(.down)
            guard units >= 1 else { return nil }
            return CGSize(width: units * 18, height: units * 32)
        case .hd720:
            return CGSize(width: 720, height: 1280)
        case .fullHD:
            return CGSize(width: 1080, height: 1920)
        case .ultraHD:
            return CGSize(width: 2160, height: 3840)
        }
    }

    func requiresUpscaling(for displaySize: CGSize) -> Bool {
        guard let size = renderSize(for: displaySize) else { return false }
        return size.width > displaySize.width || size.height > displaySize.height
    }
}
