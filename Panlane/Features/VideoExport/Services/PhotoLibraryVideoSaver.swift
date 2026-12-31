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
        do {
            try await addVideo(at: url, moving: true)
        } catch where FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            try await addVideo(at: url, moving: false)
        }
    }

    // MARK: - Private Methods

    private func addVideo(at url: URL, moving: Bool) async throws {
        let creationDate = Date()
        let timeZone = TimeZone.current

        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.creationDate = creationDate

            // Pair the save date with the device's zone so Photos won't infer it from the source.
            // Use the public setter dynamically until we build with the iOS 27.3 SDK.
            if #available(iOS 27.3, *), request.responds(to: NSSelectorFromString("setTimeZone:")) {
                request.setValue(timeZone, forKey: "timeZone")
            }

            let options = PHAssetResourceCreationOptions()
            options.shouldMoveFile = moving
            request.addResource(
                with: .video,
                fileURL: url,
                options: options
            )
        }
    }
}
