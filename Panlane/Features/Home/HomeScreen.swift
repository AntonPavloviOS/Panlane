//
//  HomeScreen.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import Foundation
import PhotosUI
import SwiftUI

struct HomeScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var viewModel: VideoImportViewModel
    @State private var isSamplePresented = false
    @State private var isVideoPickerPresented = false
    @State private var selectedVideo: PhotosPickerItem?
    @State private var overlayDelayElapsed = false

    private static let overlayDelay: Duration = .milliseconds(250)

    private var isOverlayVisible: Bool {
        viewModel.isImporting && overlayDelayElapsed
    }

    private var isImportErrorPresented: Binding<Bool> {
        Binding(
            get: {
                guard case .failed = viewModel.state else {
                    return false
                }

                return !isVideoPickerPresented
            },
            set: { isPresented in
                guard !isPresented,
                      case .failed = viewModel.state else {
                    return
                }

                viewModel.reset()
            }
        )
    }

    init(viewModel: VideoImportViewModel = VideoImportViewModel()) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            homeContent
                .toolbarVisibility(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $isSamplePresented) {
                    SampleVideoScreen()
                }
                .navigationDestination(
                    isPresented: isPlaybackPresented
                ) {
                    if case let .ready(video) = viewModel.state {
                        VideoPlaybackScreen(video: video)
                            .id(video.url)
                    }
                }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Navigation

    private var isPlaybackPresented: Binding<Bool> {
        Binding(
            get: {
                guard case .ready = viewModel.state else {
                    return false
                }

                return !isVideoPickerPresented
            },
            set: { isPresented in
                guard !isPresented,
                      !isVideoPickerPresented,
                      case .ready = viewModel.state else {
                    return
                }

                viewModel.reset()
            }
        )
    }

    private var homeContent: some View {
        HomeView(
            onChooseVideo: presentVideoPicker,
            onTrySampleVideo: presentSampleVideo
        )
            .allowsHitTesting(!viewModel.isImporting)
            .accessibilityHidden(isOverlayVisible)
            .overlay {
                if isOverlayVisible {
                    VideoImportOverlay(onCancel: viewModel.reset)
                        .transition(.opacity)
                }
            }
            .task(id: viewModel.isImporting) {
                await updateOverlayVisibility()
            }
            .photosPicker(
                isPresented: $isVideoPickerPresented,
                selection: $selectedVideo,
                matching: .videos,
                preferredItemEncoding: .current
            )
            .onChange(of: selectedVideo) { _, item in
                guard let item else { return }

                selectedVideo = nil
                viewModel.importVideo(from: item)
            }
            .alert(
                .videoImportErrorTitle,
                isPresented: isImportErrorPresented
            ) {
                if viewModel.canRetry {
                    Button(.commonRetry) {
                        viewModel.retry()
                    }
                }

                Button(.homeChooseVideo) {
                    viewModel.reset()
                    presentVideoPicker()
                }

                Button(.commonCancel, role: .cancel) {}
            } message: {
                if viewModel.canRetry {
                    Text(.videoImportErrorMessage)
                } else {
                    Text(.videoImportInvalidVideo)
                }
            }
    }

    private func presentSampleVideo() {
        guard !viewModel.isImporting, !isVideoPickerPresented else { return }

        isSamplePresented = true
    }

    private func presentVideoPicker() {
        guard !viewModel.isImporting else { return }

        isVideoPickerPresented = true
    }

    private func updateOverlayVisibility() async {
        overlayDelayElapsed = false

        guard viewModel.isImporting else { return }

        do {
            try await Task.sleep(for: Self.overlayDelay)
        } catch {
            return
        }

        guard !Task.isCancelled, viewModel.isImporting else {
            return
        }

        withAnimation(reduceMotion ? nil : .easeIn(duration: 0.15)) {
            overlayDelayElapsed = true
        }
    }
}

#Preview("Home") {
    HomeScreen()
}

#Preview("Home - Importing") {
    HomeView(onChooseVideo: {})
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .overlay {
            VideoImportOverlay(onCancel: {})
        }
}

#Preview("Home - Importing - Accessibility") {
    HomeView(onChooseVideo: {})
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .overlay {
            VideoImportOverlay(onCancel: {})
        }
        .environment(\.dynamicTypeSize, .accessibility5)
}

#if DEBUG

private nonisolated struct PreviewVideoImportService: VideoImporting {

    let error: any Error

    @concurrent
    func importVideo(
        from item: PhotosPickerItem
    ) async throws -> ImportedVideo {
        try await Task.sleep(for: .seconds(1))

        throw error
    }
}

@MainActor
private func importErrorPreview(_ error: any Error) -> some View {
    let viewModel = VideoImportViewModel(
        service: PreviewVideoImportService(error: error)
    )

    return HomeScreen(viewModel: viewModel)
        .task {
            let item = PhotosPickerItem(itemIdentifier: "preview")

            viewModel.importVideo(from: item)
        }
}

#Preview("Home - Import Error") {
    importErrorPreview(
        URLError(.notConnectedToInternet)
    )
}

#Preview("Home - Invalid Video") {
    importErrorPreview(
        VideoImportError.invalidDuration
    )
}

#endif
