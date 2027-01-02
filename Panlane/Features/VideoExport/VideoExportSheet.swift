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

    // MARK: - Properties

    let video: ImportedVideo
    let preview: ReframingPreview

    // MARK: - Private Properties

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric private var sheetHeight: CGFloat = 420
    @State private var model = VideoExportViewModel()

    // MARK: - Computed Properties

    private var shouldCenterStatus: Bool {
        switch model.state {
        case .requestingAccess, .exporting, .saving, .saved, .denied:
            true
        case .ready, .failed:
            false
        }
    }

    private var renderSize: CGSize? {
        model.quality.renderSize(
            for: video.displaySize,
            aspectRatio: preview.aspectRatio
        )
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: Spacing.large) {
                    status
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Spacing.xLarge)
                .padding(
                    .top,
                    shouldCenterStatus ? Spacing.large : Spacing.xxLarge
                )
                .padding(.bottom, Spacing.large)
                .modifier(
                    ExportStatusAlignment(isCentered: shouldCenterStatus)
                )
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: Spacing.small) {
                    actions
                }
                .padding(.horizontal, Spacing.xLarge)
                .padding(.top, Spacing.small)
                .padding(.bottom, Spacing.small)
                .background(Color(.appBackground))
            }
        }
        .frame(maxHeight: .infinity)
        .presentationDetents([.height(sheetHeight), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(.appBackground))
        .interactiveDismissDisabled(model.isBusy)
        .sensoryFeedback(.success, trigger: model.hasSaved) { _, saved in saved }
        .keepsScreenAwake(while: model.isBusy)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                model.didEnterBackground()
            }
        }
        .onDisappear { model.cancel() }
    }

    // MARK: - Private Views

    @ViewBuilder
    private var status: some View {
        switch model.state {
        case .ready:
            exportHeading
            qualityOptions

            if preview.isPastVideo(at: video.duration) {
                Text(.videoExportAudioEnd)
                    .font(Typography.caption)
                    .foregroundStyle(Color(.textSecondary))
            }
        case .requestingAccess:
            progress(.videoExportAccess)
        case .exporting:
            CircularProgressView(progress: model.exportProgress, title: .videoExportRendering)

            Text(.videoExportKeepOpen)
                .font(.subheadline)
                .foregroundStyle(Color(.textSecondary))
                .multilineTextAlignment(.center)
        case .saving:
            progress(.videoExportSaving)
        case .saved(let quality, let bytes):
            heading(.videoExportSaved, icon: "checkmark.circle")

            if let size = quality.renderSize(
                for: video.displaySize,
                aspectRatio: preview.aspectRatio
            ) {
                formatLabel(size, bytes: bytes)
            }
        case .denied:
            heading(.videoExportDenied, icon: "lock.circle")
        case .failed(let failure):
            heading(failure?.message ?? .videoExportFailed, icon: "exclamationmark.triangle")
            qualityOptions
        }
    }

    private var exportHeading: some View {
        HStack(spacing: Spacing.medium) {
            Image(systemName: preview.aspectRatio == .square ? "square" : "rectangle.portrait")
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 48, height: 48)
                .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.xSmall) {
                Text(.videoExportHeading)
                    .font(Typography.sectionTitle)
                    .accessibilityAddTraits(.isHeader)

                Text(.videoExportReadyMessage)
                    .font(.subheadline)
                    .foregroundStyle(Color(.textSecondary))
            }

            Spacer(minLength: 0)
        }
    }

    private var qualityOptions: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            VStack(spacing: Spacing.small) {
                exportRow(.videoExportAspectRatio, value: preview.aspectRatio.label)

                Divider()

                LabeledContent {
                    Picker(selection: $model.quality) {
                        Text(.videoExportAutomatic)
                            .tag(VideoExportQuality.automatic)

                        Text(verbatim: "720p")
                            .tag(VideoExportQuality.hd720)

                        Text(verbatim: "1080p")
                            .tag(VideoExportQuality.fullHD)

                        Text(verbatim: "4K")
                            .tag(VideoExportQuality.ultraHD)
                    } label: {
                        Text(.videoExportQuality)
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .padding(.trailing, -12)
                } label: {
                    Text(.videoExportQuality)
                        .foregroundStyle(Color(.textSecondary))
                }

                Divider()

                if let size = renderSize {
                    exportRow(.videoExportResolution, value: "\(Int(size.width)) × \(Int(size.height))")
                } else {
                    Text(.videoExportSizeUnavailable)
                        .font(Typography.caption)
                }

                Divider()

                exportRow(.videoExportFormat, value: "MP4")
            }
            .font(.subheadline)
            .padding(Spacing.medium)
            .background(Color(.surface), in: RoundedRectangle(cornerRadius: LayoutMetrics.panelCornerRadius))

            if model.quality.requiresUpscaling(
                for: video.displaySize,
                aspectRatio: preview.aspectRatio
            ) {
                Text(.videoExportUpscaling)
                    .font(Typography.caption)
                    .foregroundStyle(Color(.textSecondary))
            }
        }
    }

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
            .buttonStyle(.plain)
            .foregroundStyle(Color(.textSecondary))
            .frame(minHeight: LayoutMetrics.minimumTapTarget)
        }
    }

    // MARK: - Private Methods

    private func exportRow(_ title: LocalizedStringResource, value: String) -> some View {
        LabeledContent {
            Text(verbatim: value)
                .foregroundStyle(Color(.textPrimary))
        } label: {
            Text(title)
                .foregroundStyle(Color(.textSecondary))
        }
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
                .multilineTextAlignment(.center)
        }
    }

    private func progress(_ title: LocalizedStringResource) -> some View {
        ProgressView { Text(title) }
            .controlSize(.large)
            .tint(Color.accentColor)
    }

    private func save() {
        model.start(video: video, preview: preview)
    }
}

// MARK: - Export Status Alignment

private struct ExportStatusAlignment: ViewModifier {

    // MARK: - Properties

    let isCentered: Bool

    // MARK: - Methods

    @ViewBuilder
    func body(content: Content) -> some View {
        if isCentered {
            ViewThatFits(in: .vertical) {
                content
                    .fixedSize(horizontal: false, vertical: true)
                    .containerRelativeFrame(.vertical, alignment: .center)

                content
            }
        } else {
            content
        }
    }
}
