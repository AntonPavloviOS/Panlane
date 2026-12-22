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
    let url: URL

    private init(url: URL) {
        self.url = url
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            try await copyVideo(from: received.file)
        }
    }

    @concurrent
    private static func copyVideo(
        from source: URL
    ) async throws -> TemporaryVideoFile {
        try Task.checkCancellation()

        let fileManager = FileManager.default

        var destination = fileManager.temporaryDirectory
            .appending(path: "Panlane-\(UUID().uuidString)")

        if !source.pathExtension.isEmpty {
            destination.appendPathExtension(source.pathExtension)
        }

        try fileManager.copyItem(at: source, to: destination)

        let file = TemporaryVideoFile(url: destination)

        try Task.checkCancellation()

        return file
    }
}
