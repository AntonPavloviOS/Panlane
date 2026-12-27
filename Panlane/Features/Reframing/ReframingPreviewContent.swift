//
//  ReframingPreviewContent.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import AVFoundation
import SwiftUI

struct ReframingPreviewContent: View {

    let model: VideoPlaybackViewModel
    let tracking: TrackingTimeline

    @Environment(\.scenePhase) private var scenePhase

    @State private var didStartSample = false
    @State private var preview: ReframingPreview?
    @State private var selectedMode: ReframingLayout.Mode?
    @State private var preparationFailed = false
    @State private var isExportPresented = false

    private var context: ReframingLayout.Context {
        .init(source: model.video.source)
    }

    private var layout: ReframingLayout {
        context.layout(for: selectedMode, preview: preview)
    }

    private var modeSelection: Binding<ReframingLayout.Mode> {
        Binding(get: { layout.mode }, set: { selectedMode = $0 })
    }

    var body: some View {
        VStack(spacing: Spacing.small) {
            modeControl
                .padding(.horizontal, Spacing.xLarge)

            VideoPlaybackContent(model: model, layout: layout) { mapper in
                trackingBox(mapper)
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
            if context.canExport(layout) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(.videoExportTitle, systemImage: "square.and.arrow.down") {
                        model.pause()
                        isExportPresented = true
                    }
                    .labelStyle(.iconOnly)
                }
            }
        }
        .sheet(isPresented: $isExportPresented) {
            if context.canExport(layout), let preview {
                VideoExportSheet(video: model.video, preview: preview)
            }
        }
    }

    // The player and the crop path can finish preparing in either order.
    private var shouldStartSample: Bool {
        context == .demo && !didStartSample && scenePhase == .active &&
            preview != nil && model.state == .paused
    }

    // MARK: - Tracking Overlay

    @ViewBuilder
    private func trackingBox(_ mapper: VideoCoordinateMapper) -> some View {
        if model.state == .playing {
            TimelineView(.animation) { _ in
                box(mapper)
            }
        } else if model.state == .paused || model.state == .waiting {
            box(mapper)
        }
    }

    @ViewBuilder
    private func box(_ mapper: VideoCoordinateMapper) -> some View {
        if let rect = tracking.rect(at: model.player.currentTime()),
           let frame = mapper.displayRect(from: rect) {
            Path { $0.addRect(frame) }
                .stroke(Color.accentColor, lineWidth: 2)
        }
    }

    // MARK: - Preview Modes

    @ViewBuilder
    private var modeControl: some View {
        if preparationFailed {
            VStack(spacing: Spacing.small) {
                Text(.reframingPreviewUnavailable)
                    .font(.footnote)
                    .multilineTextAlignment(.center)

                Button(.commonRetry) {
                    preparationFailed = false
                }
                .buttonStyle(.bordered)
            }
        } else {
            Picker(selection: modeSelection) {
                Text(.reframingPreviewOriginal).tag(ReframingLayout.Mode.original)
                Text(.reframingPreviewVertical).tag(ReframingLayout.Mode.vertical)
                if context.allowsComparison {
                    Text(.reframingPreviewCompare).tag(ReframingLayout.Mode.compare)
                }
            } label: {
                Text(.reframingPreviewMode)
            }
            .pickerStyle(.segmented)
            .disabled(preview == nil)
            .task(id: tracking) {
                await preparePreview()
            }
        }
    }

    private func preparePreview() async {
        selectedMode = nil
        preview = nil

        do {
            let prepared = try await ReframingPreview.prepare(
                tracking: tracking,
                video: model.video
            )
            guard !Task.isCancelled else { return }
            preview = prepared
        } catch {
            guard !Task.isCancelled else { return }
            preparationFailed = true
        }
    }
}
