//
//  VideoPlaybackContent.swift.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import AVFoundation
import SwiftUI

struct VideoPlaybackContent<Overlay: View>: View {

    // MARK: - Properties

    let model: VideoPlaybackViewModel
    let layout: ReframingLayout
    let makeOverlay: (VideoCoordinateMapper) -> Overlay

    // MARK: - Private Properties

    @State private var videoRect: CGRect = .zero

    // MARK: - Initialization

    init(
        model: VideoPlaybackViewModel,
        layout: ReframingLayout = ReframingLayout(),
        @ViewBuilder makeOverlay: @escaping (VideoCoordinateMapper) -> Overlay
    ) {
        self.model = model
        self.layout = layout
        self.makeOverlay = makeOverlay
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: Spacing.small) {
            VideoPlayerView(player: model.player) { rect in
                videoRect = rect
            }
            .modifier(PlaybackViewport(model: model, layout: layout))
            .overlay {
                if layout.mode == .original, !videoRect.isEmpty {
                    GeometryReader { geometry in
                        let rect = AVMakeRect(
                            aspectRatio: model.video.displaySize,
                            insideRect: CGRect(
                                origin: .zero,
                                size: geometry.size
                            )
                        )

                        if let mapper = VideoCoordinateMapper(videoRect: rect) {
                            makeOverlay(mapper)
                        }
                    }
                }
            }
            .overlay {
                if model.state == .preparing ||
                    model.state == .waiting {
                    PlaybackProgressView()
                        .allowsHitTesting(false)
                }
            }

            PlaybackControlsView(model: model)
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
    }
}

// MARK: - Player Layout

private struct PlaybackViewport: ViewModifier {

    // MARK: - Properties

    let model: VideoPlaybackViewModel
    let layout: ReframingLayout

    // MARK: - Methods

    func body(content: Content) -> some View {
        let playing = model.state == .playing
        let stillTime: CMTime? = playing ? nil : model.player.currentTime()
        let paused = layout.preview == nil || !playing

        GeometryReader { viewport in
            TimelineView(.animation(paused: paused)) { _ in
                let time = stillTime ?? model.player.currentTime()
                let frames = layout.frames(at: time, in: viewport.size, spacing: Spacing.small)

                panes(content, frames: frames)
                    .frame(width: viewport.size.width, height: viewport.size.height)
                    .overlay {
                        if layout.preview?.isPastVideo(at: time) == true {
                            Text(.reframingPreviewVideoEnded)
                                .multilineTextAlignment(.center)
                                .padding()
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Color(.appBackground))
                        }
                    }
            }
        }
        .clipped()
        .aspectRatio(layout.aspectSize(for: model.video.displaySize), contentMode: .fit)
    }

    // MARK: - Private Methods

    private func panes(_ content: Content, frames: ReframingLayout.Frames) -> some View {
        let isComparing = frames.center != nil

        return HStack(spacing: isComparing ? Spacing.small : 0) {
            if ReframingLayout.Context(source: model.video.source).allowsComparison {
                // Keep the sample's second layer attached to the shared player between mode changes.
                let center = frames.center ?? CGRect(origin: .zero, size: frames.pane)
                VideoPlayerView(player: model.player) { _ in }
                    .modifier(CropPane(frame: center, size: isComparing ? frames.pane : .zero))
                    .overlay(alignment: .top) {
                        if isComparing {
                            caption(Text(.reframingPreviewCenter))
                        }
                    }
                    .allowsHitTesting(isComparing)
                    .accessibilityHidden(!isComparing)
            }

            content
                .modifier(CropPane(frame: frames.player, size: frames.pane))
                .overlay(alignment: .top) {
                    if isComparing {
                        caption(Text(.reframingPreviewAuto))
                    }
                }
        }
    }

    private func caption(_ text: Text) -> some View {
        text
            .font(.caption.weight(.semibold))
            .lineLimit(2)
            .minimumScaleFactor(0.75)
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(.textPrimary))
            .padding(.horizontal, Spacing.small)
            .padding(.vertical, 4)
            .background(Color(.appBackground).opacity(0.9), in: Capsule())
            .padding(Spacing.small)
            .allowsHitTesting(false)
    }
}

private struct CropPane: ViewModifier {

    // MARK: - Properties

    let frame: CGRect
    let size: CGSize

    // MARK: - Methods

    func body(content: Content) -> some View {
        content
            .frame(width: frame.width, height: frame.height)
            .position(x: frame.midX, y: frame.midY)
            .frame(width: size.width, height: size.height)
            .clipped()
            .contentShape(Rectangle())
    }
}

// MARK: - Loading Indicator

private struct PlaybackProgressView: View {

    // MARK: - Private Properties

    @State private var isVisible = false

    // MARK: - Body

    var body: some View {
        ProgressView()
            .controlSize(.large)
            .tint(Color.accentColor)
            .accessibilityLabel(Text(.videoPlaybackLoading))
            .opacity(isVisible ? 1 : 0)
            .accessibilityHidden(!isVisible)
            .task {
                do {
                    try await Task.sleep(for: .milliseconds(250))
                    isVisible = true
                } catch {
                    return
                }
            }
    }
}
