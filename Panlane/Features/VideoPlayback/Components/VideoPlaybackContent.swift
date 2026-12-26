//
//  VideoPlaybackContent.swift.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import AVFoundation
import SwiftUI

struct VideoPlaybackContent<Overlay: View>: View {

    let model: VideoPlaybackViewModel
    let reframing: ReframingPreview?
    let makeOverlay: (VideoCoordinateMapper) -> Overlay

    @State private var videoRect: CGRect = .zero

    init(
        model: VideoPlaybackViewModel,
        reframing: ReframingPreview? = nil,
        @ViewBuilder makeOverlay: @escaping (VideoCoordinateMapper) -> Overlay
    ) {
        self.model = model
        self.reframing = reframing
        self.makeOverlay = makeOverlay
    }

    var body: some View {
        VStack(spacing: Spacing.small) {
            VideoPlayerView(player: model.player) { rect in
                videoRect = rect
            }
            .modifier(PlaybackViewport(model: model, preview: reframing))
            .overlay {
                if reframing == nil,
                   let mapper = VideoCoordinateMapper(videoRect: videoRect) {
                    makeOverlay(mapper)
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

    let model: VideoPlaybackViewModel
    let preview: ReframingPreview?

    func body(content: Content) -> some View {
        let aspect = preview == nil ? model.video.displaySize : ReframingPreview.aspectSize
        let playing = model.state == .playing
        let stillTime: CMTime? = playing ? nil : model.player.currentTime()

        // Keep a single player layer mounted when changing the preview mode.
        GeometryReader { viewport in
            TimelineView(.animation(paused: preview == nil || !playing)) { _ in
                let time = stillTime ?? model.player.currentTime()
                let frame = preview?.playerFrame(at: time, in: viewport.size)
                    ?? CGRect(origin: .zero, size: viewport.size)

                content
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
                    .frame(width: viewport.size.width, height: viewport.size.height)
                    .overlay {
                        if preview?.isPastVideo(at: time) == true {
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
        .aspectRatio(aspect, contentMode: .fit)
    }
}

// MARK: - Loading Indicator

private struct PlaybackProgressView: View {

    @State private var isVisible = false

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
