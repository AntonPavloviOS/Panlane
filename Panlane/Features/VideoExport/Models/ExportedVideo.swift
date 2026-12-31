//
//  ExportedVideo.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import Foundation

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
