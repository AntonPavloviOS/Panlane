//
//  ReframingPreviewContent.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreMedia
import SwiftUI

struct ReframingPreviewContent: View {

    // MARK: - Nested Types

    private nonisolated struct PreviewRequest: Equatable, Sendable {
        let tracking: TrackingTimeline
        let aspectRatio: ReframingAspectRatio
    }

    // MARK: - Properties

    let model: VideoPlaybackViewModel
    let tracking: TrackingTimeline

    // MARK: - Private Properties

    @Environment(\.scenePhase) private var scenePhase

    @State private var didStartSample = false
    @State private var preview: ReframingPreview?
    @State private var preparedTracking: TrackingTimeline?
    @State private var aspectRatio: ReframingAspectRatio = .nineBySixteen
    @State private var selectedMode: ReframingLayout.Mode?
    @State private var preparationFailed = false
    @State private var isExportPresented = false

    // MARK: - Computed Properties

    private var context: ReframingLayout.Context {
        .init(source: model.video.source)
    }

    private var layout: ReframingLayout {
        context.layout(for: selectedMode, preview: preview)
    }

    private var modeSelection: Binding<ReframingLayout.Mode> {
        Binding(get: { layout.mode }, set: { selectedMode = $0 })
    }

    // The player and the crop path can finish preparing in either order.
    private var shouldStartSample: Bool {
        context == .demo && !didStartSample && scenePhase == .active &&
            preview != nil && model.state == .paused
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: Spacing.small) {
            modeControl
                .padding(.horizontal, Spacing.xLarge)

            VideoPlaybackContent(model: model, layout: layout) { mapper in
                TrackingBox(model: model, tracking: tracking, mapper: mapper)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: shouldStartSample, initial: true) { _, ready in
            guard ready else { return }
            didStartSample = true
            model.togglePlayback()
        }
        .toolbar {
            if context.canExport(layout), let preview {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(.videoExportAction) {
                        model.pause()
                        isExportPresented = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.accentColor)
                    .foregroundStyle(Color(.onAccent))
                    .accessibilityLabel(Text(preview.aspectRatio.exportTitle))
                    .disabled(preview.aspectRatio != aspectRatio || preparationFailed)
                }
            }
        }
        .sheet(isPresented: $isExportPresented) {
            if context.canExport(layout), let preview, preview.aspectRatio == aspectRatio {
                VideoExportSheet(video: model.video, preview: preview)
            }
        }
    }

    // MARK: - Preview Modes

    @ViewBuilder
    private var modeControl: some View {
        if preparationFailed {
            VStack(spacing: Spacing.small) {
                Text(.reframingPreviewUnavailable)
                    .font(Typography.caption)
                    .multilineTextAlignment(.center)

                Button(.commonRetry) {
                    preparationFailed = false
                }
                .buttonStyle(.bordered)
            }
        } else {
            let request = PreviewRequest(tracking: tracking, aspectRatio: aspectRatio)
            ReframingModeControl(
                mode: modeSelection,
                aspectRatio: $aspectRatio,
                allowsComparison: context.allowsComparison
            )
            .disabled(preview == nil)
            .task(id: request) {
                await preparePreview(request)
            }
        }
    }

    // MARK: - Private Methods

    private func preparePreview(_ request: PreviewRequest) async {
        guard !Task.isCancelled else { return }
        if preparedTracking != request.tracking {
            selectedMode = nil
            preview = nil
        }
        guard preview?.aspectRatio != request.aspectRatio else { return }

        // Keep the current player and framing visible until the replacement is ready.
        do {
            let prepared = try await ReframingPreview.prepare(
                tracking: request.tracking,
                video: model.video,
                aspectRatio: request.aspectRatio,
                knownVideoTrackEnd: preview?.videoTrackEnd
            )
            guard !Task.isCancelled, aspectRatio == request.aspectRatio else { return }
            preparedTracking = request.tracking
            preview = prepared
        } catch {
            guard !Task.isCancelled, aspectRatio == request.aspectRatio else { return }
            preparationFailed = true
        }
    }
}

// MARK: - Tracking Overlay

private struct TrackingBox: View {

    // MARK: - Properties

    let model: VideoPlaybackViewModel
    let tracking: TrackingTimeline
    let mapper: VideoCoordinateMapper

    // MARK: - Body

    var body: some View {
        if model.state == .playing {
            TimelineView(.animation) { _ in
                box(at: model.frameTime)
            }
        } else if model.state != .preparing {
            box(at: model.frameTime)
        }
    }

    // MARK: - Private Methods

    @ViewBuilder
    private func box(at time: CMTime) -> some View {
        if let rect = tracking.rect(at: time),
           let frame = mapper.displayRect(from: rect) {
            Path { $0.addRect(frame) }
                .stroke(Color.accentColor, lineWidth: 2)
        }
    }
}
