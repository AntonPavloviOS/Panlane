//
//  TemporaryVideoFile.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import CoreTransferable
import Foundation
import UniformTypeIdentifiers

nonisolated final class TemporaryVideoFile: Transferable {

    // MARK: - Properties

    let url: URL

    // MARK: - Private Properties

    private let directoryURL: URL

    // MARK: - Lifecycle

    private init(fileExtension: String) throws {
        let fileManager = FileManager.default
        let name = "Panlane-\(UUID().uuidString)"

        let directory = fileManager.temporaryDirectory
            .appending(path: name, directoryHint: .isDirectory)

        try fileManager.createDirectory(
            at: directory,
            withIntermediateDirectories: false
        )

        var destination = directory.appending(path: name)

        if !fileExtension.isEmpty {
            destination.appendPathExtension(fileExtension)
        }

        self.directoryURL = directory
        self.url = destination
    }

    deinit {
        try? FileManager.default.removeItem(at: directoryURL)
    }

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
        write: @Sendable (URL) throws -> Void
    ) async throws -> TemporaryVideoFile {
        try Task.checkCancellation()

        let file = try TemporaryVideoFile(
            fileExtension: fileExtension
        )

        try write(file.url)

        try Task.checkCancellation()

        return file
    }
}
