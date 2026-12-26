//
//  VideoExportSheet.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import SwiftUI
import UIKit

struct VideoExportSheet: View {

    let video: ImportedVideo
    let preview: ReframingPreview

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var model = VideoExportViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xLarge) {
                status
                actions
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(Spacing.xLarge)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(.appBackground))
        .interactiveDismissDisabled(model.isBusy)
        .onDisappear { model.cancel() }
    }

    // MARK: - Status

    @ViewBuilder
    private var status: some View {
        switch model.state {
        case .ready:
            heading(.videoExportTitle, icon: "rectangle.portrait")
            Text(.videoExportFormat)
                .foregroundStyle(Color(.textSecondary))
            if preview.isPastVideo(at: video.duration) {
                Text(.videoExportAudioEnd)
                    .font(.footnote)
                    .foregroundStyle(Color(.textSecondary))
            }
        case .requestingAccess:
            progress(.videoExportAccess)
        case .exporting:
            progress(.videoExportRendering)
        case .saving:
            progress(.videoExportSaving)
        case .saved:
            heading(.videoExportSaved, icon: "checkmark.circle")
        case .denied:
            heading(.videoExportDenied, icon: "lock.circle")
        case .failed:
            heading(.videoExportFailed, icon: "exclamationmark.triangle")
        }
    }

    private func heading(_ title: LocalizedStringResource, icon: String) -> some View {
        VStack(spacing: Spacing.small) {
            Image(systemName: icon)
                .font(.largeTitle)
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
                .foregroundStyle(Color(.textPrimary))
        }
    }

    private func progress(_ title: LocalizedStringResource) -> some View {
        ProgressView { Text(title) }
            .controlSize(.large)
            .tint(Color.accentColor)
    }

    // MARK: - Actions

    @ViewBuilder
    private var actions: some View {
        switch model.state {
        case .ready:
            Button(.videoExportSave, systemImage: "square.and.arrow.down", action: save)
                .buttonStyle(PrimaryButtonStyle())
        case .saved:
            Button(.commonDone) { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
        case .denied:
            if let settings = URL(string: UIApplication.openSettingsURLString) {
                Button(.videoExportSettings) { openURL(settings) }
                    .buttonStyle(PrimaryButtonStyle())
            }
            Button(.commonRetry, action: save)
                .buttonStyle(.bordered)
        case .failed:
            Button(.commonRetry, action: save)
                .buttonStyle(PrimaryButtonStyle())
        case .requestingAccess, .exporting, .saving:
            EmptyView()
        }

        if model.state != .saving, model.state != .saved {
            Button(.commonCancel, role: .cancel) {
                model.cancel()
                dismiss()
            }
            .buttonStyle(.bordered)
        }
    }

    private func save() {
        model.start(video: video, preview: preview)
    }
}
