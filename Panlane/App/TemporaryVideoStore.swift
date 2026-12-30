//
//  TemporaryVideoStore.swift
//  Panlane
//
//  Created by Anton on 12/30/26.
//

import Foundation
import os

/// Serializes cold-launch cleanup and allocation. Video I/O stays with the caller.
actor TemporaryVideoStore {

    // MARK: - Nested Types

    /// The last owner removes just this operation's directory, including partial output.
    nonisolated final class Workspace: Sendable {

        // MARK: - Properties

        let url: URL

        // MARK: - Private Properties

        private let container: URL
        private let directory: URL

        // MARK: - Initialization

        fileprivate init(in container: URL, fileExtension: String) throws {
            let name = UUID().uuidString
            let directory = container.appending(path: name)
            var destination = directory.appending(path: "Panlane-\(name)")
            if !fileExtension.isEmpty {
                destination.appendPathExtension(fileExtension)
            }

            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
            self.container = container
            self.directory = directory
            url = destination
        }

        deinit {
            if TemporaryVideoStore.isRealDirectory(container) {
                try? FileManager.default.removeItem(at: directory)
            }
        }
    }

    // MARK: - Static Properties

    static let shared = TemporaryVideoStore(temporaryDirectory: FileManager.default.temporaryDirectory)

    // MARK: - Private Properties

    private let temporaryDirectory: URL
    private let container: URL
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "Panlane",
        category: "TemporaryVideoStore"
    )
    private var didCleanUp = false

    // MARK: - Initialization

    init(temporaryDirectory: URL) {
        self.temporaryDirectory = temporaryDirectory
        container = temporaryDirectory.appending(path: "Panlane")
    }

    // MARK: - Methods

    // No suspension between cleanup and allocation, even if the first import beats the launch task.
    func cleanUpOnce() {
        guard !didCleanUp else { return }
        didCleanUp = true

        // Older builds wrote Panlane-<UUID> directories and Panlane-<UUID>.mp4 directly in tmp.
        removeAbandonedItems(in: temporaryDirectory, matching: ownsLegacyVideo)

        guard Self.isRealDirectory(container) else { return }
        removeAbandonedItems(in: container) { entry in
            let name = entry.lastPathComponent
            return UUID(uuidString: name)?.uuidString == name && Self.isRealDirectory(entry)
        }
    }

    func makeWorkspace(fileExtension: String) throws -> Workspace {
        try Task.checkCancellation()
        cleanUpOnce()
        try Task.checkCancellation()

        // The system can purge temporary storage between operations.
        try FileManager.default.createDirectory(at: container, withIntermediateDirectories: true)
        guard Self.isRealDirectory(container) else { throw CocoaError(.fileWriteFileExists) }
        return try Workspace(in: container, fileExtension: fileExtension)
    }

    // MARK: - Private Methods

    private nonisolated static func isRealDirectory(_ url: URL) -> Bool {
        // A cached result may predate a purge or replacement of the directory.
        var entry = url
        entry.removeAllCachedResourceValues()
        let values = try? entry.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        return values?.isDirectory == true && values?.isSymbolicLink == false
    }

    private func removeAbandonedItems(in directory: URL, matching ownsItem: (URL) throws -> Bool) {
        let manager = FileManager.default
        let entries: [URL]
        do {
            entries = try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        } catch {
            logger.error("Could not list temporary videos. Will retry on next launch.")
            return
        }

        for entry in entries {
            do {
                guard try ownsItem(entry) else { continue }
                try manager.removeItem(at: entry)
            } catch {
                logger.error("Could not clean up a temporary video. Will retry on next launch.")
            }
        }
    }

    private func ownsLegacyVideo(at url: URL) throws -> Bool {
        let prefix = "Panlane-"
        let stem = url.deletingPathExtension().lastPathComponent
        guard stem.hasPrefix(prefix),
              let id = UUID(uuidString: String(stem.dropFirst(prefix.count))),
              stem == prefix + id.uuidString
        else { return false }

        let values = try url.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey, .isRegularFileKey])
        guard values.isSymbolicLink == false else { return false }

        let name = url.lastPathComponent
        return (values.isDirectory == true && name == stem)
            || (values.isRegularFile == true && name == "\(stem).mp4")
    }
}
