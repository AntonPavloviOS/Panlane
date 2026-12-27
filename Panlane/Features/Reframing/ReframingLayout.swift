//
//  ReframingLayout.swift
//  Panlane
//
//  Created by Anton on 12/27/26.
//

import CoreGraphics
import CoreMedia

/// A single playback timestamp drives the whole preview, including both comparison panes.
nonisolated struct ReframingLayout: Sendable {

    enum Mode: Hashable, Sendable {
        case original
        case vertical
        case compare
    }

    enum Context: Equatable, Sendable {
        case library
        case demo

        init(source: ImportedVideo.Source) {
            switch source {
            case .photoLibrary:
                self = .library
            case .sample:
                self = .demo
            }
        }

        var allowsComparison: Bool { self == .demo }

        func layout(for selection: Mode?, preview: ReframingPreview?) -> ReframingLayout {
            let mode: Mode
            switch selection {
            case .original:
                mode = .original
            case .vertical:
                mode = .vertical
            case .compare, nil:
                mode = allowsComparison ? .compare : .vertical
            }
            return ReframingLayout(mode: mode, preview: preview)
        }

        func canExport(_ layout: ReframingLayout) -> Bool {
            self == .library && layout.mode == .vertical
        }
    }

    struct Frames: Equatable, Sendable {
        let pane: CGSize
        let player: CGRect
        let center: CGRect?
    }

    let mode: Mode
    let preview: ReframingPreview?

    init(mode: Mode = .original, preview: ReframingPreview? = nil) {
        self.mode = preview == nil ? .original : mode
        self.preview = mode == .original ? nil : preview
    }

    func aspectSize(for source: CGSize) -> CGSize {
        let vertical = ReframingPreview.aspectSize
        switch mode {
        case .original:
            return source
        case .vertical:
            return vertical
        case .compare:
            return CGSize(width: 2 * vertical.width, height: vertical.height)
        }
    }

    func frames(at time: CMTime, in bounds: CGSize, spacing: CGFloat) -> Frames {
        guard bounds.width.isFinite, bounds.height.isFinite,
              bounds.width > 0, bounds.height > 0 else {
            return Frames(pane: .zero, player: .zero, center: nil)
        }

        guard let preview else {
            return Frames(pane: bounds, player: CGRect(origin: .zero, size: bounds), center: nil)
        }

        guard mode == .compare else {
            let player = preview.playerFrame(at: time, in: bounds)
            return Frames(pane: bounds, player: player, center: nil)
        }

        let aspect = ReframingPreview.aspectSize
        let gap = spacing.isFinite ? max(0, spacing) : 0
        let scale = min((bounds.width - gap) / (2 * aspect.width), bounds.height / aspect.height)
        guard scale > 0 else {
            return Frames(pane: .zero, player: .zero, center: nil)
        }

        let pane = CGSize(width: aspect.width * scale, height: aspect.height * scale)
        let player = preview.playerFrame(at: time, in: pane)

        // The source scale is identical on both sides. Only the crop origin changes.
        let center = CGRect(
            x: (pane.width - player.width) / 2,
            y: (pane.height - player.height) / 2,
            width: player.width,
            height: player.height
        )
        return Frames(pane: pane, player: player, center: center)
    }
}
