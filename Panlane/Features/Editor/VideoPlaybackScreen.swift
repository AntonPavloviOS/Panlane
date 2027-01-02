//
//  VideoPlaybackScreen.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import CoreMedia
import SwiftUI

struct VideoPlaybackScreen: View {

    // MARK: - Properties

    let video: ImportedVideo

    // MARK: - Private Properties

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var viewModel: VideoPlaybackViewModel?
    @State private var tracking = ObjectTrackingViewModel()
    @State private var selection: SubjectSelection?

    // MARK: - Computed Properties

    private var showsTracking: Bool {
        if case .idle = tracking.state {
            return false
        }

        return true
    }

    private var isPreview: Bool {
        if case .ready = tracking.state { return true }
        return false
    }

    private var navigationTitleResource: LocalizedStringResource {
        switch tracking.state {
        case .idle: .videoPlaybackTitle
        case .ready: .objectTrackingPreviewTitle
        case .analyzing, .failed: .objectTrackingTitle
        }
    }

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
                } else if showsTracking {
                    ObjectTrackingScreen(
                        playback: viewModel,
                        tracking: tracking,
                        selection: selection
                    ) {
                        returnToSelection(viewModel)
                    }
                } else {
                    selectionContent(viewModel)
                }
            }
        }
        .navigationTitle(Text(navigationTitleResource))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isPreview)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(navigationTitleResource)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
            }
            if isPreview {
                ToolbarItem(placement: .topBarLeading) {
                    Button(.commonClose, systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                }
            }
        }
        .toolbarVisibility(.visible, for: .navigationBar)
        .keepsScreenAwake(while: tracking.isAnalyzing)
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

            if phase == .background {
                tracking.didEnterBackground()
            }
        }
        .onChange(of: viewModel?.state) { _, state in
            if state != .paused, !showsTracking {
                selection = nil
            }

            if state == .failed {
                tracking.reset()
            }
        }
        .onDisappear {
            tracking.reset()
        }
    }

    // MARK: - Subject Selection

    private func selectionContent(
        _ model: VideoPlaybackViewModel
    ) -> some View {
        let canSelect = model.state == .paused ||
            model.state == .playing

        return GeometryReader { geometry in
            let videoWidth = geometry.splitLeadingWidth
            let layout = videoWidth == nil
                ? AnyLayout(VStackLayout(spacing: Spacing.small))
                : AnyLayout(HStackLayout(spacing: 0))

            layout {
                VideoPlaybackContent(model: model) { mapper in
                    SubjectSelectionOverlay(
                        mapper: mapper,
                        selection: $selection
                    ) { rect in
                        guard let time = model.pauseAndGetCurrentTime() else {
                            return
                        }

                        selection = SubjectSelection(
                            normalizedRect: rect,
                            frameTime: time
                        )
                    }
                    .allowsHitTesting(canSelect)
                    .accessibilityHidden(!canSelect)
                }
                .frame(width: videoWidth)

                VStack(spacing: Spacing.small) {
                    SubjectSelectionInstructions(
                        hasSelection: selection != nil,
                        isAtEnd: model.state == .ended,
                        centersInstructions: !video.isLandscape || videoWidth != nil
                    )

                    selectionActionButton(model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(.commonReset) {
                    selection = nil
                }
                .disabled(selection == nil)
            }
        }
    }

    private func selectionActionButton(
        _ model: VideoPlaybackViewModel
    ) -> some View {
        Button(
            .objectTrackingAction,
            systemImage: "viewfinder"
        ) {
            trackSubject(model)
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(selection == nil || model.state != .paused)
        .padding(.horizontal, Spacing.xLarge)
        .padding(.bottom, Spacing.xxLarge)
    }

    // MARK: - Private Methods

    private func trackSubject(_ model: VideoPlaybackViewModel) {
        guard let rect = selection?.normalizedRect,
              let time = model.pauseAndGetCurrentTime(),
              let subject = SubjectSelection(normalizedRect: rect, frameTime: time) else {
            return
        }

        selection = subject
        tracking.startTracking(in: video, from: subject)
    }

    private func returnToSelection(_ model: VideoPlaybackViewModel) {
        tracking.reset()

        guard let tracked = selection,
              model.state != .paused || model.frameTime != tracked.frameTime else {
            return
        }

        selection = nil
        Task {
            if await model.show(tracked.frameTime) {
                selection = tracked
            }
        }
    }
}
