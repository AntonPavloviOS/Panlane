//
//  TemporaryVideoCleanup.swift
//  Panlane
//
//  Created by Anton on 12/29/26.
//

import Foundation
import os

/// Removes abandoned video copies once per process, before this launch creates new ones.
actor TemporaryVideoCleanup {

    // MARK: - Static Properties

    static let shared = TemporaryVideoCleanup(directory: FileManager.default.temporaryDirectory)

    // MARK: - Private Properties

    private let directory: URL
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "Panlane",
        category: "TemporaryVideoCleanup"
    )
    private var didRun = false

    // MARK: - Initialization

    init(directory: URL) {
        self.directory = directory
    }

    // MARK: - Methods

    // Keep this pass synchronous inside the actor. Concurrent callers wait for the same pass.
    func runOnce() {
        guard !didRun else { return }
        didRun = true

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
                guard try ownsVideo(at: entry) else { continue }
                try manager.removeItem(at: entry)
            } catch {
                logger.error("Could not clean up a temporary video. Will retry on next launch.")
            }
        }
    }

    // MARK: - Private Methods

    private func ownsVideo(at url: URL) throws -> Bool {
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
