//
//  HomeScreen.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import PhotosUI
import SwiftUI

struct HomeScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var viewModel = VideoImportViewModel()
    @State private var isVideoPickerPresented = false
    @State private var selectedVideo: PhotosPickerItem?
    @State private var overlayDelayElapsed = false

    private static let overlayDelay: Duration = .milliseconds(250)

    private var isOverlayVisible: Bool {
        viewModel.isImporting && overlayDelayElapsed
    }

    var body: some View {
        HomeView(onChooseVideo: presentVideoPicker)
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
