//
//  HomeScreen.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import PhotosUI
import SwiftUI

struct HomeScreen: View {
    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @State private var viewModel = VideoImportViewModel()
    @State private var isVideoPickerPresented = false
    @State private var pendingVideo: PhotosPickerItem?

    var body: some View {
        HomeView(
            onChooseVideo: presentVideoPicker
        )
        .disabled(viewModel.isImporting)
        .accessibilityHidden(viewModel.isImporting)
        .overlay {
            if viewModel.isImporting {
                VideoImportOverlay(
                    onCancel: viewModel.reset
                )
                .transition(.opacity)
            }
        }
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.2),
            value: viewModel.isImporting
        )
        .sheet(
            isPresented: $isVideoPickerPresented,
            onDismiss: importPendingVideo
        ) {
            VideoPickerSheet { item in
                pendingVideo = item
            }
        }
    }

    // MARK: - Actions

    private func presentVideoPicker() {
        pendingVideo = nil
        isVideoPickerPresented = true
    }

    private func importPendingVideo() {
        guard let item = pendingVideo else { return }

        pendingVideo = nil

        viewModel.importVideo(from: item)
    }
}

#Preview("Home") {
    HomeScreen()
}

#Preview("Home - Importing") {
    HomeView(onChooseVideo: {})
        .disabled(true)
        .overlay {
            VideoImportOverlay(onCancel: {})
        }
}

#Preview("Home - Importing - Accessibility") {
    HomeView(onChooseVideo: {})
        .disabled(true)
        .overlay {
            VideoImportOverlay(onCancel: {})
        }
        .environment(\.dynamicTypeSize, .accessibility5)
}
