//
//  VideoExportSheet.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import Foundation
import SwiftUI
import UIKit

extension ReframingAspectRatio {
    var exportTitle: LocalizedStringResource {
        switch self {
        case .nineBySixteen: .videoExportTitle
        case .fourByFive: .videoExportFourByFiveTitle
        case .square: .videoExportSquareTitle
        }
    }
}

struct VideoExportSheet: View {

    let video: ImportedVideo
    let preview: ReframingPreview

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var model = VideoExportViewModel()

    var body: some View {
        ViewThatFits(in: .vertical) {
            if model.state == .ready {
                content(statusPadding: Spacing.xLarge + Spacing.small)
            }

            ScrollView {
                content(statusPadding: 0)
            }
            .defaultScrollAnchor(.center, for: .alignment)
        }
        .frame(maxHeight: .infinity)
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(.appBackground))
        .interactiveDismissDisabled(model.isBusy)
        .onDisappear { model.cancel() }
    }

    private func content(statusPadding: CGFloat) -> some View {
        VStack(spacing: Spacing.xLarge) {
            // Symmetric padding keeps the heading in place as the actions move down.
            VStack(spacing: Spacing.xLarge) {
                status
            }
            .padding(.vertical, statusPadding)

            actions
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(Spacing.xLarge)
    }

    // MARK: - Status

    @ViewBuilder
    private var status: some View {
        switch model.state {
        case .ready:
            heading(
                preview.aspectRatio.exportTitle,
                icon: preview.aspectRatio == .square ? "square" : "rectangle.portrait"
            )
            qualityOptions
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
        case .saved(let quality, let bytes):
            heading(.videoExportSaved, icon: "checkmark.circle")
            if let size = quality.renderSize(for: video.displaySize, aspectRatio: preview.aspectRatio) {
                formatLabel(size, bytes: bytes)
            }
        case .denied:
            heading(.videoExportDenied, icon: "lock.circle")
        case .failed:
            heading(.videoExportFailed, icon: "exclamationmark.triangle")
            qualityOptions
        }
    }

    // MARK: - Quality

    private var renderSize: CGSize? {
        model.quality.renderSize(for: video.displaySize, aspectRatio: preview.aspectRatio)
    }

    private var qualityOptions: some View {
        VStack(spacing: Spacing.small) {
            LabeledContent {
                Picker(selection: $model.quality) {
                    Text(.videoExportAutomatic).tag(VideoExportQuality.automatic)
                    qualityLabel(.hd720, portraitLabel: "720p").tag(VideoExportQuality.hd720)
                    qualityLabel(.fullHD, portraitLabel: "1080p").tag(VideoExportQuality.fullHD)
                    qualityLabel(.ultraHD, portraitLabel: "4K").tag(VideoExportQuality.ultraHD)
                } label: {
                    Text(.videoExportQuality)
                }
                .pickerStyle(.menu)
                .labelsHidden()
            } label: {
                Text(.videoExportQuality)
            }

            if let size = renderSize {
                formatLabel(size)
                if model.quality.requiresUpscaling(for: video.displaySize, aspectRatio: preview.aspectRatio) {
                    Text(.videoExportUpscaling)
                        .font(.footnote)
                        .foregroundStyle(Color(.textSecondary))
                }
            } else {
                Text(.videoExportSizeUnavailable)
                    .font(.footnote)
            }
        }
    }

    private func qualityLabel(_ quality: VideoExportQuality, portraitLabel: String) -> Text {
        guard preview.aspectRatio != .nineBySixteen,
              let size = quality.renderSize(for: video.displaySize, aspectRatio: preview.aspectRatio) else {
            return Text(verbatim: portraitLabel)
        }
        return Text(verbatim: "\(Int(size.width)) × \(Int(size.height))")
    }

    private func formatLabel(_ size: CGSize, bytes: Int64? = nil) -> some View {
        var label = "MP4 · \(Int(size.width)) × \(Int(size.height))"
        if let bytes {
            label += " · " + ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        }
        return Text(verbatim: label)
            .font(.subheadline)
            .foregroundStyle(Color(.textSecondary))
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
                .disabled(renderSize == nil)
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
                .disabled(renderSize == nil)
        case .requestingAccess, .exporting, .saving:
            EmptyView()
        }

        if model.state != .saving, !model.hasSaved {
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
