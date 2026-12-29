//
//  PhotoLibraryVideoSaver.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import Foundation
import Photos

nonisolated protocol VideoSaving: Sendable {
    @concurrent
    func requestAccess() async throws -> Bool

    @concurrent
    func save(_ file: ExportedVideo) async throws
}

nonisolated struct PhotoLibraryVideoSaver: VideoSaving {

    // MARK: - Nested Types

    enum ConfigurationError: Error {
        case missingUsageDescription
    }

    // MARK: - Methods

    @concurrent
    func requestAccess() async throws -> Bool {
        // A misconfigured target must fail before calling a privacy-sensitive API.
        let key = "NSPhotoLibraryAddUsageDescription"
        guard let reason = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ConfigurationError.missingUsageDescription
        }

        try Task.checkCancellation()
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        return status == .authorized || status == .limited
    }

    @concurrent
    func save(_ file: ExportedVideo) async throws {
        let interval = PipelineInterval("SaveToPhotos")
        defer { interval?.end() }

        // Photos reads the file asynchronously. Keep its owner alive through the transaction.
        defer { withExtendedLifetime(file) {} }
        let url = file.url
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(
                with: .video,
                fileURL: url,
                options: nil
            )
        }
    }
}
