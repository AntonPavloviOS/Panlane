//
//  TemporaryVideoStoreTests.swift
//  Panlane
//
//  Created by Anton on 12/30/26.
//

import Foundation
import Testing

@testable import Panlane

@Suite("Temporary video storage")
struct TemporaryVideoStoreTests {

    // MARK: - Private Properties

    private let manager = FileManager.default

    // MARK: - Tests

    @Test("Remove interrupted imports and partial exports from older versions")
    func removesAbandonedVideos() async throws {
        let root = try makeDirectory()
        defer { try? manager.removeItem(at: root) }

        let imported = root.appending(path: "Panlane-\(UUID().uuidString)")
        let empty = root.appending(path: "Panlane-\(UUID().uuidString)")
        let exported = root.appending(path: "Panlane-\(UUID().uuidString).mp4")
        try manager.createDirectory(at: imported, withIntermediateDirectories: false)
        try manager.createDirectory(at: empty, withIntermediateDirectories: false)
        try Data([1]).write(to: imported.appending(path: "clip.mov"))
        try Data([2]).write(to: exported)

        await TemporaryVideoStore(temporaryDirectory: root).cleanUpOnce()

        let remaining = try manager.contentsOfDirectory(atPath: root.path)
        #expect(remaining.isEmpty)
    }

    @Test("Keep unrelated names, mismatched file types and symbolic links")
    func preservesUnrelatedItems() async throws {
        let root = try makeDirectory()
        defer { try? manager.removeItem(at: root) }

        let stem = "Panlane-\(UUID().uuidString)"
        let other = root.appending(path: "Panlane-not-a-uuid")
        let link = root.appending(path: "Panlane-\(UUID().uuidString)")
        try manager.createDirectory(at: other, withIntermediateDirectories: false)
        try manager.createDirectory(at: root.appending(path: "\(stem).mp4"), withIntermediateDirectories: false)
        try manager.createSymbolicLink(at: link, withDestinationURL: other)
        try Data([1]).write(to: other.appending(path: "keep.mov"))
        for name in [stem, "\(stem).txt", "\(stem).mp4.bak", "Panlane-not-a-uuid.mp4", "other.mp4"] {
            try Data([2]).write(to: root.appending(path: name))
        }
        let before = try manager.subpathsOfDirectory(atPath: root.path).sorted()

        await TemporaryVideoStore(temporaryDirectory: root).cleanUpOnce()

        let after = try manager.subpathsOfDirectory(atPath: root.path).sorted()
        #expect(after == before)
    }

    @Test("Cold launch removes only abandoned workspaces from the video directory")
    func cleanUpAfterTermination() async throws {
        let root = try makeDirectory()
        defer { try? manager.removeItem(at: root) }

        let container = root.appending(path: "Panlane")
        let partial = container.appending(path: UUID().uuidString)
        let empty = container.appending(path: UUID().uuidString)
        let unrelated = container.appending(path: "keep")
        let link = container.appending(path: UUID().uuidString)
        let regular = container.appending(path: UUID().uuidString)
        try manager.createDirectory(at: partial, withIntermediateDirectories: true)
        try manager.createDirectory(at: empty, withIntermediateDirectories: false)
        try manager.createDirectory(at: unrelated, withIntermediateDirectories: false)
        try manager.createSymbolicLink(at: link, withDestinationURL: unrelated)
        try Data([1]).write(to: partial.appending(path: "interrupted.mp4"))
        try Data([2]).write(to: regular)

        await TemporaryVideoStore(temporaryDirectory: root).cleanUpOnce()

        let remaining = try manager.contentsOfDirectory(atPath: container.path)
        let kept = [unrelated, link, regular].map(\.lastPathComponent)
        #expect(Set(remaining) == Set(kept))
    }

    @Test("Concurrent import and export can start before the launch task without losing either file")
    func preservesCurrentSession() async throws {
        let root = try makeDirectory()
        defer { try? manager.removeItem(at: root) }

        let store = TemporaryVideoStore(temporaryDirectory: root)
        let container = root.appending(path: "Panlane")
        let abandoned = container.appending(path: UUID().uuidString)
        try manager.createDirectory(at: abandoned, withIntermediateDirectories: true)

        async let importing = TemporaryVideoFile.create(fileExtension: "mov", store: store) { destination in
            try Data([1]).write(to: destination)
        }
        async let exporting = ExportedVideo(store: store)
        let (source, output) = try await (importing, exporting)
        defer { withExtendedLifetime((source, output)) {} }

        #expect(!manager.fileExists(atPath: abandoned.path))
        #expect(!manager.fileExists(atPath: output.url.path))
        try Data([2]).write(to: output.url)
        await store.cleanUpOnce()

        let folders = try manager.contentsOfDirectory(atPath: container.path)
        let sourceFolder = source.url.deletingLastPathComponent()
        let outputFolder = output.url.deletingLastPathComponent()
        #expect(sourceFolder != outputFolder)
        let active = [sourceFolder, outputFolder].map(\.lastPathComponent)
        #expect(Set(folders) == Set(active))
        let original = try Data(contentsOf: source.url)
        let exported = try Data(contentsOf: output.url)
        #expect(original == Data([1]))
        #expect(exported == Data([2]))
    }

    @Test("A link in place of the video directory is never followed for cleanup or allocation")
    func refusesLinkedContainer() async throws {
        let root = try makeDirectory()
        defer { try? manager.removeItem(at: root) }

        let other = root.appending(path: "other")
        let existing = other.appending(path: UUID().uuidString)
        try manager.createDirectory(at: existing, withIntermediateDirectories: true)
        try manager.createSymbolicLink(at: root.appending(path: "Panlane"), withDestinationURL: other)
        let store = TemporaryVideoStore(temporaryDirectory: root)
        await store.cleanUpOnce()

        await #expect(throws: CocoaError.self) {
            _ = try await ExportedVideo(store: store)
        }

        let remaining = try manager.contentsOfDirectory(atPath: other.path)
        #expect(remaining == [existing.lastPathComponent])
    }

    @Test("A new export recreates the container after temporary storage is purged")
    func recreatesContainer() async throws {
        let root = try makeDirectory()
        defer { try? manager.removeItem(at: root) }

        let store = TemporaryVideoStore(temporaryDirectory: root)
        let container = root.appending(path: "Panlane")
        try manager.createDirectory(at: container, withIntermediateDirectories: false)
        await store.cleanUpOnce()
        try manager.removeItem(at: container)

        let output = try await ExportedVideo(store: store)
        defer { withExtendedLifetime(output) {} }
        try Data([1]).write(to: output.url)
        let folders = try manager.contentsOfDirectory(atPath: container.path)
        #expect(folders == [output.url.deletingLastPathComponent().lastPathComponent])
    }

    @Test("An import cancelled after writing releases the whole workspace")
    func cancelledImport() async throws {
        let root = try makeDirectory()
        defer { try? manager.removeItem(at: root) }

        let store = TemporaryVideoStore(temporaryDirectory: root)
        let operation = Task {
            try await TemporaryVideoFile.create(fileExtension: "mov", store: store) { destination in
                try Data([1]).write(to: destination)
                withUnsafeCurrentTask { $0?.cancel() }
            }
        }
        await #expect(throws: CancellationError.self) {
            _ = try await operation.value
        }

        let remaining = try manager.contentsOfDirectory(atPath: root.appending(path: "Panlane").path)
        #expect(remaining.isEmpty)
    }

    // MARK: - Private Methods

    private func makeDirectory() throws -> URL {
        let root = manager.temporaryDirectory.appending(path: UUID().uuidString)
        try manager.createDirectory(at: root, withIntermediateDirectories: false)
        return root
    }
}
