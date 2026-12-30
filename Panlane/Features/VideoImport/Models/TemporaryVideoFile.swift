//
//  TemporaryVideoFile.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import CoreTransferable
import Foundation
import UniformTypeIdentifiers

nonisolated struct TemporaryVideoFile: Transferable {

    // MARK: - Private Properties

    private let workspace: TemporaryVideoStore.Workspace

    // MARK: - Computed Properties

    var url: URL { workspace.url }

    // MARK: - Transferable

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let source = received.file

            return try await create(
                fileExtension: source.pathExtension
            ) { destination in
                try FileManager.default.copyItem(
                    at: source,
                    to: destination
                )
            }
        }
    }

    // MARK: - File Creation

    @concurrent
    static func create(
        fileExtension: String,
        store: TemporaryVideoStore = .shared,
        write: @Sendable (URL) throws -> Void
    ) async throws -> TemporaryVideoFile {
        let workspace = try await store.makeWorkspace(fileExtension: fileExtension)
        try Task.checkCancellation()
        try write(workspace.url)
        try Task.checkCancellation()

        return TemporaryVideoFile(workspace: workspace)
    }
}
