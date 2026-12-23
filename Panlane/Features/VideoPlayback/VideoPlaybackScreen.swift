//
//  VideoPlaybackScreen.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import SwiftUI

struct VideoPlaybackScreen: View {
    let video: ImportedVideo
    var onReframe: ((ImportedVideo, SubjectSelection) -> Void)? = nil

    @Environment(\.scenePhase) private var scenePhase

    @State private var viewModel: VideoPlaybackViewModel?
    @State private var videoRect: CGRect = .zero
    @State private var selection: SubjectSelection?

    // MARK: - Body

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
        .toolbar {
            if let viewModel, viewModel.state != .failed {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(.commonReset) {
                        selection = nil
                    }
                    .disabled(selection == nil)
                }
            }
        }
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
        .onChange(of: viewModel?.state) { _, state in
            if state != .paused {
                selection = nil
            }
        }
    }

    // MARK: - Playback Content

    private func playbackContent(
        _ model: VideoPlaybackViewModel
    ) -> some View {
        VStack(spacing: Spacing.small) {
            VStack(spacing: Spacing.small) {
                VideoPlayerView(player: model.player) { rect in
                    videoRect = rect
                }
                .overlay {
                    selectionOverlay(model)
                }
                .aspectRatio(video.displaySize, contentMode: .fit)
                .overlay {
                    if model.state == .preparing ||
                        model.state == .waiting {
                        PlaybackProgressView()
                    }
                }

                PlaybackControlsView(model: model)
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )

            SubjectSelectionInstructions(
                hasSelection: selection != nil,
                isAtEnd: model.state == .ended
            )

            reframeButton
        }
    }
    
    // MARK: - Reframe Action

    private var reframeButton: some View {
        Button(
            .subjectSelectionReframeVideo,
            systemImage: "viewfinder"
        ) {
            guard let selection else { return }

            onReframe?(video, selection)
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(selection == nil || onReframe == nil)
        .padding(.horizontal, Spacing.xLarge)
        .padding(.bottom, Spacing.small)
    }

    // MARK: - Subject Selection

    @ViewBuilder
    private func selectionOverlay(
        _ model: VideoPlaybackViewModel
    ) -> some View {
        if let mapper = VideoCoordinateMapper(
            videoRect: videoRect
        ) {
            SubjectSelectionOverlay(
                mapper: mapper,
                selection: $selection
            ) { rect in
                selectSubject(in: rect, using: model)
            }
            .accessibilityHidden(
                model.state != .paused &&
                model.state != .playing
            )
        }
    }

    private func selectSubject(
        in rect: CGRect,
        using model: VideoPlaybackViewModel
    ) {
        guard let frameTime = model.pauseAndGetCurrentTime() else {
            return
        }

        selection = SubjectSelection(
            normalizedRect: rect,
            frameTime: frameTime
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
