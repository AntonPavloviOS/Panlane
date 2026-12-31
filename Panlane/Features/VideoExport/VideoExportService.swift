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

nonisolated struct ExportedVideo: Sendable {

    // MARK: - Private Properties

    private let workspace: TemporaryVideoStore.Workspace

    // MARK: - Computed Properties

    var url: URL { workspace.url }

    // MARK: - Initialization

    init(store: TemporaryVideoStore = .shared) async throws {
        workspace = try await store.makeWorkspace(fileExtension: "mp4")
    }

    // MARK: - Methods

    // Read only the finished file's metadata, off the main actor.
    @concurrent
    func byteCount() async -> Int64? {
        guard let bytes = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              bytes > 0 else { return nil }
        return Int64(bytes)
    }
}

typealias ExportProgress = @MainActor @Sendable (Double) -> Void

nonisolated protocol VideoExporting: Sendable {
    @concurrent
    func export(
        video: ImportedVideo,
        preview: ReframingPreview,
        quality: VideoExportQuality,
        progress: @escaping ExportProgress
    ) async throws -> ExportedVideo
}

nonisolated struct VideoExportService: VideoExporting {

    // MARK: - Methods

    @concurrent
    func export(
        video: ImportedVideo,
        preview: ReframingPreview,
        quality: VideoExportQuality = .automatic,
        progress: @escaping ExportProgress = { _ in }
    ) async throws -> ExportedVideo {
        let interval = PipelineInterval("ExportVideo")
        defer { interval?.end() }
        defer { withExtendedLifetime(video) {} }

        try Task.checkCancellation()

        let (session, size) = try await makeSession(video: video, preview: preview, quality: quality)
        try Task.checkCancellation()
        let output: ExportedVideo
        if #available(iOS 26.0, *),
           quality == .hd720,
           session.presetName == AVAssetExportPresetHEVCHighestQuality,
           let composition = session.videoComposition,
           let encoded = try await HDVideoEncoder.encode(
               asset: session.asset, composition: composition, range: session.timeRange,
               progress: progress
           ) {
            output = encoded
        } else {
            try Task.checkCancellation()
            output = try await ExportedVideo()
            try Task.checkCancellation()

            let states = session.states(updateInterval: 0.1)

            let observer = Task {
                var limiter = ProcessingProgress()
                for await state in states {
                    guard !Task.isCancelled else { return }

                    if case .exporting(let value) = state,
                       let fraction = limiter.update(value.fractionCompleted) {
                        await progress(fraction)
                    }
                }
            }

            defer { observer.cancel() }

            try await session.export(to: output.url, as: .mp4)
        }
        try Task.checkCancellation()
        try await verifySize(of: output.url, expected: size)
        try Task.checkCancellation()
        await progress(1)
        return output
    }

    // MARK: - Session Configuration

    private func makeSession(
        video: ImportedVideo,
        preview: ReframingPreview,
        quality: VideoExportQuality
    ) async throws -> (AVAssetExportSession, CGSize) {
        try Task.checkCancellation()
        let asset = AVURLAsset(url: video.url)
        let track = try await VideoFrameReader().videoTrack(in: asset)
        let range = try await track.load(.timeRange)
        guard let plan = VideoExportPlan(
            video: video, preview: preview, trackRange: range, quality: quality
        ) else {
            throw VideoExportError.invalidTimeline
        }

        try Task.checkCancellation()
        if plan.canPassThrough, let session = try await passthrough(for: asset) {
            return (session, plan.renderSize)
        }

        let composition = try await makeComposition(
            asset: asset, track: track, plan: plan
        )
        let session = try await encodingSession(
            asset: asset, composition: composition, timeRange: plan.timeRange
        )
        return (session, plan.renderSize)
    }

    private func passthrough(for asset: AVURLAsset) async throws -> AVAssetExportSession? {
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let preset = AVAssetExportPresetPassthrough
        guard tracks.count == 1,
              await AVAssetExportSession.compatibility(
                  ofExportPreset: preset, with: asset, outputFileType: .mp4
              ),
              let session = AVAssetExportSession(asset: asset, presetName: preset),
              session.supportedFileTypes.contains(.mp4) else {
            return nil
        }
        return session
    }

    private func encodingSession(
        asset: AVURLAsset,
        composition: AVVideoComposition,
        timeRange: CMTimeRange
    ) async throws -> AVAssetExportSession {
        // Resolution is set by the composition. Prefer HEVC at every size.
        let presets = [AVAssetExportPresetHEVCHighestQuality, AVAssetExportPresetHighestQuality]

        for preset in presets {
            try Task.checkCancellation()
            guard await AVAssetExportSession.compatibility(
                ofExportPreset: preset, with: asset, outputFileType: .mp4
            ), let session = AVAssetExportSession(asset: asset, presetName: preset) else {
                continue
            }
            session.timeRange = timeRange
            session.videoComposition = composition
            if session.supportedFileTypes.contains(.mp4) {
                return session
            }
        }
        throw VideoExportError.unsupportedExport
    }

    // Check metadata without decoding frames. Never label a downscaled file as 4K.
    private func verifySize(of url: URL, expected: CGSize) async throws {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard let track = tracks.first else { throw VideoExportError.unsupportedExport }
        let (size, transform) = try await track.load(.naturalSize, .preferredTransform)
        let bounds = CGRect(origin: .zero, size: size).applying(transform).standardized
        guard bounds.size == expected else { throw VideoExportError.unsupportedExport }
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
            configuration.renderSize = plan.renderSize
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
            composition.renderSize = plan.renderSize
            composition.frameDuration = plan.frameDuration
            composition.sourceTrackIDForFrameTiming = track.trackID
            return composition
        }
    }
}
