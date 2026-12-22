//
//  VideoPlaybackScreen.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import SwiftUI

struct VideoPlaybackScreen: View {
    let video: ImportedVideo

    @Environment(\.scenePhase) private var scenePhase

    @State private var viewModel: VideoPlaybackViewModel?

    var body: some View {
        ZStack {
            Color(.appBackground)
                .ignoresSafeArea()

            if let viewModel {
                if viewModel.state == .failed {
                    ContentUnavailableView(
                        .videoPlaybackErrorTitle,
                        systemImage: "video.slash"
                    )
                } else {
                    playbackContent(viewModel)
                }
            }
        }
        .navigationTitle(.videoPlaybackTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .task {
            if viewModel == nil {
                viewModel = VideoPlaybackViewModel(video: video)
            }

            await viewModel?.observePlayback()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                viewModel?.pause()
            }
        }
    }

    // MARK: - Playback Content

    private func playbackContent(
        _ model: VideoPlaybackViewModel
    ) -> some View {
        VStack(spacing: Spacing.small) {
            VideoPlayerView(player: model.player)
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity
                )
                .overlay {
                    if model.state == .preparing ||
                        model.state == .waiting {
                        PlaybackProgressView()
                    }
                }

            Button(action: model.togglePlayback) {
                if model.state == .ended {
                    Label(
                        .videoPlaybackReplay,
                        systemImage: "arrow.counterclockwise"
                    )
                } else if model.showsPause {
                    Label(
                        .videoPlaybackPause,
                        systemImage: "pause.fill"
                    )
                } else {
                    Label(
                        .videoPlaybackPlay,
                        systemImage: "play.fill"
                    )
                }
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(!model.canTogglePlayback)
            .padding(.horizontal)
            .padding(.bottom, Spacing.small)
        }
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
