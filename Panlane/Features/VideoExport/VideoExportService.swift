//
//  VideoExportService.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import AVFoundation
import Foundation

nonisolated enum VideoExportError: Error, Equatable {
    case invalidTimeline
    case unsupportedExport
}

/// Owns a single private output. Dropping a failed or cancelled export also removes partial data.
nonisolated final class ExportedVideo: Sendable {
    let url = FileManager.default.temporaryDirectory
        .appending(path: "Panlane-\(UUID().uuidString).mp4")

    deinit {
        try? FileManager.default.removeItem(at: url)
    }
}

nonisolated protocol VideoExporting: Sendable {
    @concurrent
    func export(video: ImportedVideo, preview: ReframingPreview) async throws -> ExportedVideo
}

nonisolated struct VideoExportService: VideoExporting {

    @concurrent
    func export(
        video: ImportedVideo,
        preview: ReframingPreview
    ) async throws -> ExportedVideo {
        defer { withExtendedLifetime(video) {} }
        try Task.checkCancellation()

        let asset = AVURLAsset(url: video.url)
        let track = try await VideoFrameReader().videoTrack(in: asset)
        let range = try await track.load(.timeRange)

        guard let plan = VideoExportPlan(video: video, preview: preview, trackRange: range) else {
            throw VideoExportError.invalidTimeline
        }

        let composition = try await makeComposition(asset: asset, track: track, plan: plan)
        try Task.checkCancellation()

        // Keep the original audio in sync, clipping both streams to the visible video.
        guard let session = AVAssetExportSession(
            asset: asset,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw VideoExportError.unsupportedExport
        }

        session.timeRange = plan.timeRange
        session.videoComposition = composition
        guard session.supportedFileTypes.contains(.mp4) else {
            throw VideoExportError.unsupportedExport
        }

        let output = ExportedVideo()
        try await session.export(to: output.url, as: .mp4)
        try Task.checkCancellation()
        return output
    }

    // MARK: - Video Composition

    private func makeComposition(
        asset: AVURLAsset,
        track: AVAssetTrack,
        plan: VideoExportPlan
    ) async throws -> AVVideoComposition {
        if #available(iOS 26.0, *) {
            var layer = AVVideoCompositionLayerInstruction.Configuration(trackID: track.trackID)
            try plan.forEachRamp { range, start, end in
                layer.addTransformRamp(.init(timeRange: range, start: start, end: end))
            }

            let instruction = AVVideoCompositionInstruction.Configuration(
                layerInstructions: [AVVideoCompositionLayerInstruction(configuration: layer)],
                timeRange: plan.timeRange
            )
            var configuration = try await AVVideoComposition.Configuration(for: asset)
            configuration.instructions = [AVVideoCompositionInstruction(configuration: instruction)]
            configuration.renderSize = VideoExportPlan.renderSize
            configuration.frameDuration = plan.frameDuration
            configuration.sourceTrackIDForFrameTiming = track.trackID
            return AVVideoComposition(configuration: configuration)
        } else {
            let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
            try plan.forEachRamp { range, start, end in
                layer.setTransformRamp(fromStart: start, toEnd: end, timeRange: range)
            }

            let instruction = AVMutableVideoCompositionInstruction()
            instruction.timeRange = plan.timeRange
            instruction.layerInstructions = [layer]

            let composition = AVMutableVideoComposition()
            composition.instructions = [instruction]
            composition.renderSize = VideoExportPlan.renderSize
            composition.frameDuration = plan.frameDuration
            composition.sourceTrackIDForFrameTiming = track.trackID
            return composition
        }
    }
}
