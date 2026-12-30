//
//  VideoImportService.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import AVFoundation
import Foundation
import PhotosUI
import SwiftUI

nonisolated struct VideoImportService: VideoImporting {

    // MARK: - Photo Library

    @concurrent
    func importVideo(
        from item: PhotosPickerItem
    ) async throws -> ImportedVideo {
        let interval = PipelineInterval("ImportVideo")
        defer { interval?.end() }

        // Finish legacy cleanup before the picker stages a file with its original name.
        await TemporaryVideoStore.shared.cleanUpOnce()
        try Task.checkCancellation()

        let file = try await VideoFileTransfer.load { completion in
            item.loadTransferable(
                type: TemporaryVideoFile.self,
                completionHandler: completion
            )
        }

        try Task.checkCancellation()

        return try await prepareVideo(
            from: .photoLibrary(file)
        )
    }

    // MARK: - Sample Video

    @concurrent
    func importSample(
        named name: String,
        withExtension fileExtension: String,
        in bundle: Bundle = .main
    ) async throws -> ImportedVideo {
        try Task.checkCancellation()

        guard let url = bundle.url(
            forResource: name,
            withExtension: fileExtension
        ) else {
            throw VideoImportError.sampleVideoNotFound
        }

        return try await prepareVideo(
            from: .sample(url)
        )
    }

    // MARK: - Video Preparation

    private func prepareVideo(
        from source: ImportedVideo.Source
    ) async throws -> ImportedVideo {
        let asset = AVURLAsset(url: source.url)

        let track = try await videoTrack(in: asset)

        let (isPlayable, duration) = try await asset.load(
            .isPlayable,
            .duration
        )

        try Task.checkCancellation()

        guard isPlayable else {
            throw VideoImportError.videoNotPlayable
        }

        guard duration.isNumeric, duration > .zero else {
            throw VideoImportError.invalidDuration
        }

        let (naturalSize, preferredTransform, nominalFrameRate) =
            try await track.load(
                .naturalSize,
                .preferredTransform,
                .nominalFrameRate
            )

        try Task.checkCancellation()

        let video = ImportedVideo(
            source: source,
            duration: duration,
            naturalSize: naturalSize,
            preferredTransform: preferredTransform,
            nominalFrameRate: nominalFrameRate
        )

        guard isValid(video.naturalSize),
              isValid(video.displaySize) else {
            throw VideoImportError.invalidDimensions
        }

        return video
    }

    // MARK: - Validation

    private func videoTrack(
        in asset: AVURLAsset
    ) async throws -> AVAssetTrack {
        let tracks = try await asset.loadTracks(
            withMediaType: .video
        )

        try Task.checkCancellation()

        guard !tracks.isEmpty else {
            throw VideoImportError.missingVideoTrack
        }

        for track in tracks {
            let (isEnabled, isPlayable) = try await track.load(
                .isEnabled,
                .isPlayable
            )

            try Task.checkCancellation()

            if isEnabled && isPlayable {
                return track
            }
        }

        throw VideoImportError.videoNotPlayable
    }

    private func isValid(_ size: CGSize) -> Bool {
        size.width.isFinite &&
            size.height.isFinite &&
            size.width > 0 &&
            size.height > 0
    }
}
