//
//  ReframingPreviewContent.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import SwiftUI

struct ReframingPreviewContent<Overlay: View>: View {

    let model: VideoPlaybackViewModel
    let tracking: TrackingTimeline
    @ViewBuilder let makeOverlay: (VideoCoordinateMapper) -> Overlay

    @State private var preview: ReframingPreview?
    @State private var isVertical = false
    @State private var preparationFailed = false
    @State private var isExportPresented = false

    var body: some View {
        VStack(spacing: Spacing.small) {
            modeControl
                .padding(.horizontal, Spacing.xLarge)

            VideoPlaybackContent(
                model: model,
                reframing: isVertical ? preview : nil,
                makeOverlay: makeOverlay
            )
        }
        .toolbar {
            if isVertical, preview != nil {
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
            if let preview {
                VideoExportSheet(video: model.video, preview: preview)
            }
        }
    }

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
            Picker(selection: $isVertical) {
                Text(.reframingPreviewOriginal).tag(false)
                Text(.reframingPreviewVertical).tag(true)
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
        isVertical = false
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
