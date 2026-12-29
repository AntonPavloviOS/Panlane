//
//  TemporaryVideoFileTests.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import Foundation
import Testing

@testable import Panlane

@Suite("Temporary Video File")
struct TemporaryVideoFileTests {

    // MARK: - Nested Types

    private nonisolated struct WriteFailure: Error {
        let url: URL
    }

    // MARK: - Tests

    @Test("Failed write removes the partially written file")
    func failedWriteRemovesPartialFile() async throws {
        do {
            _ = try await TemporaryVideoFile.create(
                fileExtension: "mov"
            ) { destination in
                try Data([0x01, 0x02, 0x03]).write(
                    to: destination
                )

                throw WriteFailure(url: destination)
            }

            Issue.record("Expected the file write to fail.")
        } catch let error as WriteFailure {
            let fileManager = FileManager.default
            let directory = error.url.deletingLastPathComponent()

            #expect(!fileManager.fileExists(atPath: error.url.path))
            #expect(!fileManager.fileExists(atPath: directory.path))
        }
    }

    @Test("Successful write preserves file contents and extension")
    func successfulWritePreservesFile() async throws {
        let data = Data([0x01, 0x02, 0x03])

        let file = try await TemporaryVideoFile.create(
            fileExtension: "mov"
        ) { destination in
            try data.write(to: destination)
        }

        try withExtendedLifetime(file) {
            let contents = try Data(contentsOf: file.url)

            #expect(contents == data)
            #expect(file.url.pathExtension == "mov")
        }
    }
}
