//
//  VideoPlaybackContent.swift.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import SwiftUI

struct VideoPlaybackContent<Overlay: View>: View {

    let model: VideoPlaybackViewModel
    @ViewBuilder let makeOverlay: (VideoCoordinateMapper) -> Overlay

    @State private var videoRect: CGRect = .zero

    var body: some View {
        VStack(spacing: Spacing.small) {
            VideoPlayerView(player: model.player) { rect in
                videoRect = rect
            }
            .overlay {
                if let mapper = VideoCoordinateMapper(
                    videoRect: videoRect
                ) {
                    makeOverlay(mapper)
                }
            }
            .aspectRatio(
                model.video.displaySize,
                contentMode: .fit
            )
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
