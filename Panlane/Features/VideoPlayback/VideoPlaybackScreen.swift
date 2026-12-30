//
//  VideoPlaybackScreen.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import SwiftUI

struct VideoPlaybackScreen: View {

    // MARK: - Properties

    let video: ImportedVideo

    var onReframe: ((ImportedVideo, SubjectSelection) -> Void)?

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

    private var actionTitle: LocalizedStringResource {
        onReframe == nil
            ? .objectTrackingAction
            : .subjectSelectionReframeVideo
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
                    )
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

        return VStack(spacing: Spacing.small) {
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

            SubjectSelectionInstructions(
                hasSelection: selection != nil,
                isAtEnd: model.state == .ended,
                centersInstructions: !video.isLandscape
            )

            selectionActionButton(model)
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
            actionTitle,
            systemImage: "viewfinder"
        ) {
            guard model.state == .paused,
                  let selection else {
                return
            }

            if let onReframe {
                onReframe(video, selection)
            } else {
                tracking.startTracking(
                    in: video,
                    from: selection
                )
            }
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(selection == nil || model.state != .paused)
        .padding(.horizontal, Spacing.xLarge)
        .padding(.bottom, Spacing.xxLarge)
    }
}
