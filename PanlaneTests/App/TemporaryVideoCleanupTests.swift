//
//  TemporaryVideoCleanupTests.swift
//  Panlane
//
//  Created by Anton on 12/29/26.
//

import Foundation
import Testing

@testable import Panlane

@Suite("Temporary video cleanup")
struct TemporaryVideoCleanupTests {

    // MARK: - Private Properties

    private let manager = FileManager.default

    // MARK: - Tests

    @Test("Remove interrupted imports, empty workspaces and partial MP4 exports")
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

        await TemporaryVideoCleanup(directory: root).runOnce()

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

        await TemporaryVideoCleanup(directory: root).runOnce()

        let after = try manager.subpathsOfDirectory(atPath: root.path).sorted()
        #expect(after == before)
    }

    @Test("A second caller in the same launch must leave active files alone")
    func preservesCurrentSession() async throws {
        let root = try makeDirectory()
        defer { try? manager.removeItem(at: root) }

        let cleanup = TemporaryVideoCleanup(directory: root)
        await cleanup.runOnce()

        let imported = root.appending(path: "Panlane-\(UUID().uuidString)")
        let exported = root.appending(path: "Panlane-\(UUID().uuidString).mp4")
        try manager.createDirectory(at: imported, withIntermediateDirectories: false)
        try Data([1]).write(to: exported)
        await cleanup.runOnce()
        #expect(manager.fileExists(atPath: imported.path))
        #expect(manager.fileExists(atPath: exported.path))

        await TemporaryVideoCleanup(directory: root).runOnce()
        #expect(!manager.fileExists(atPath: imported.path))
        #expect(!manager.fileExists(atPath: exported.path))
    }

    // MARK: - Private Methods

    private func makeDirectory() throws -> URL {
        let root = manager.temporaryDirectory.appending(path: UUID().uuidString)
        try manager.createDirectory(at: root, withIntermediateDirectories: false)
        return root
    }
}
