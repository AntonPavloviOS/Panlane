//
//  SampleVideoScreen.swift
//  Panlane
//
//  Created by Anton on 12/27/26.
//

import SwiftUI

struct SampleVideoScreen: View {

    // MARK: - Nested Types

    private enum Phase {
        case loading
        case ready(VideoPlaybackViewModel, TrackingTimeline)
        case failed
    }

    // MARK: - Private Properties

    @Environment(\.scenePhase) private var scenePhase

    @State private var phase: Phase = .loading
    @State private var attempt = 0

    // MARK: - Body

    var body: some View {
        ZStack {
            Color(.appBackground)
                .ignoresSafeArea()

            switch phase {
            case .loading:
                ProgressView()
                    .controlSize(.large)
                    .tint(Color.accentColor)
                    .accessibilityLabel(Text(.videoPlaybackLoading))

            case .ready(let playback, let tracking):
                ReframingPreviewContent(model: playback, tracking: tracking)
                    .onChange(of: scenePhase) { _, next in
                        if next != .active {
                            playback.pause()
                        }
                    }

            case .failed:
                ContentUnavailableView {
                    Label(.videoPlaybackErrorTitle, systemImage: "video.slash")
                } description: {
                    Text(.sampleVideoErrorMessage)
                } actions: {
                    Button(.commonRetry) {
                        attempt += 1
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .navigationTitle(Text(.sampleVideoTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .task(id: attempt) {
            await loadSample()
        }
    }

    // MARK: - Private Methods

    private func loadSample() async {
        phase = .loading
        do {
            let sample = try await SampleVideo.load()
            try Task.checkCancellation()
            let playback = VideoPlaybackViewModel(video: sample.video)
            phase = .ready(playback, sample.tracking)
            await playback.observePlayback()
            if !Task.isCancelled, playback.state == .failed {
                phase = .failed
            }
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed
        }
    }
}
