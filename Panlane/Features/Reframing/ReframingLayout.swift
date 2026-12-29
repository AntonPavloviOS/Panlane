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

    // MARK: - Nested Types

    enum Mode: Hashable, Sendable {
        case original
        case reframed
        case compare
    }

    enum Context: Equatable, Sendable {

        // MARK: - Cases

        case library
        case demo

        // MARK: - Computed Properties

        var allowsComparison: Bool { self == .demo }

        // MARK: - Initialization

        init(source: ImportedVideo.Source) {
            switch source {
            case .photoLibrary:
                self = .library
            case .sample:
                self = .demo
            }
        }

        // MARK: - Methods

        func layout(for selection: Mode?, preview: ReframingPreview?) -> ReframingLayout {
            let mode: Mode
            switch selection {
            case .original:
                mode = .original
            case .reframed:
                mode = .reframed
            case .compare, nil:
                mode = allowsComparison ? .compare : .reframed
            }
            return ReframingLayout(mode: mode, preview: preview)
        }

        func canExport(_ layout: ReframingLayout) -> Bool {
            self == .library && layout.mode == .reframed
        }
    }

    struct Frames: Equatable, Sendable {
        let pane: CGSize
        let player: CGRect
        let center: CGRect?
    }

    // MARK: - Properties

    let mode: Mode
    let preview: ReframingPreview?

    // MARK: - Initialization

    init(mode: Mode = .original, preview: ReframingPreview? = nil) {
        self.mode = preview == nil ? .original : mode
        self.preview = mode == .original ? nil : preview
    }

    // MARK: - Methods

    func aspectSize(for source: CGSize) -> CGSize {
        guard let aspect = preview?.aspectRatio.size else { return source }
        guard mode == .compare else { return aspect }
        return CGSize(width: 2 * aspect.width, height: aspect.height)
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

        let aspect = preview.aspectRatio.size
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
