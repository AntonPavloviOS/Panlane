//
//  VideoExportViewModelTests.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import Foundation
import Testing

@testable import Panlane

@MainActor
@Suite("Save a vertical video", .timeLimit(.minutes(1)))
struct VideoExportViewModelTests {

    // MARK: - Private Properties

    private let video: ImportedVideo
    private let preview: ReframingPreview

    // MARK: - Initialization

    init() throws {
        let source = ExportFixture.video()
        video = source
        preview = try ExportFixture.preview(for: source)
    }

    // MARK: - Tests

    @Test("Success reports the finished file size and the quality selected at launch")
    func savedDetails() async throws {
        let steps = ExportSteps(
            render: { quality in
                #expect(quality == .ultraHD)
                let file = try await ExportedVideo()
                try Data(repeating: 1, count: 12_345).write(to: file.url)
                return file
            },
            write: { file in
                // The handoff may consume the temporary file.
                try FileManager.default.removeItem(at: file.url)
            }
        )
        let model = VideoExportViewModel(exporter: steps, library: steps)
        #expect(model.quality == .automatic)
        model.quality = .ultraHD
        let operation = try #require(model.start(video: video, preview: preview))
        model.quality = .hd720
        await operation.wait()
        #expect(model.state == .saved(quality: .ultraHD, byteCount: 12_345))
        #expect(model.hasSaved)
    }

    @Test("An unavailable file size never blocks a successful save")
    func unavailableFileSize() async throws {
        let steps = ExportSteps()
        let model = VideoExportViewModel(exporter: steps, library: steps)
        let operation = try #require(model.start(video: video, preview: preview))
        await operation.wait()
        #expect(model.state == .saved(quality: .automatic, byteCount: nil))
    }

    @Test("Denied access does not start an encoder or write to Photos")
    func denied() async throws {
        let steps = ExportSteps(
            allowed: false,
            render: { _ in
                Issue.record("Unexpected render")
                return try await ExportedVideo()
            },
            write: { _ in Issue.record("Unexpected save") }
        )
        let model = VideoExportViewModel(exporter: steps, library: steps)
        let operation = try #require(model.start(video: video, preview: preview))
        #expect(model.state == .requestingAccess)
        await operation.wait()
        #expect(model.state == .denied)
        #expect(!model.isBusy)
    }

    @Test("A cancelled renderer cannot deliver its stale file after a retry")
    func cancelAndRetry() async throws {
        let gate = AsyncStream<CheckedContinuation<Void, Never>>.makeStream()
        let rendered = SavedFiles()
        let saved = SavedFiles()
        let steps = ExportSteps(
            render: { _ in
                defer { gate.continuation.finish() }
                let file = try await ExportedVideo()
                try Data([1]).write(to: file.url)
                await rendered.record(file.url)
                await withCheckedContinuation { reply in
                    gate.continuation.yield(reply)
                }
                return file
            },
            write: { file in await saved.record(file.url) }
        )
        var iterator = gate.stream.makeAsyncIterator()
        let model = VideoExportViewModel(exporter: steps, library: steps)
        let first = try #require(model.start(video: video, preview: preview))
        let delayedValue = await iterator.next()
        let delayed = try #require(delayedValue)
        #expect(model.state == .exporting)
        #expect(model.exportProgress == 0.5)
        #expect(model.canCancel)
        model.cancel()
        #expect(model.state == .ready)
        #expect(model.exportProgress == 0)

        let retry = try #require(model.start(video: video, preview: preview))
        let latestValue = await iterator.next()
        let latest = try #require(latestValue)
        latest.resume()
        await retry.wait()
        delayed.resume()
        await first.wait()

        #expect(model.hasSaved)
        let outputs = await rendered.urls
        try #require(outputs.count == 2)
        let urls = await saved.urls
        #expect(urls == [outputs[1]])
        for output in outputs {
            let directory = output.deletingLastPathComponent()
            #expect(!FileManager.default.fileExists(atPath: directory.path(percentEncoded: false)))
        }
    }

    @Test("A Photos transaction cannot be duplicated or cancelled after handoff")
    func oneSave() async throws {
        let gate = AsyncStream<CheckedContinuation<Void, Never>>.makeStream()
        let steps = ExportSteps(write: { _ in
            await withCheckedContinuation { reply in
                gate.continuation.yield(reply)
            }
        })
        var iterator = gate.stream.makeAsyncIterator()
        let model = VideoExportViewModel(exporter: steps, library: steps)
        let operation = try #require(model.start(video: video, preview: preview))
        #expect(model.start(video: video, preview: preview) == nil)
        let replyValue = await iterator.next()
        let reply = try #require(replyValue)
        #expect(model.state == .saving)
        #expect(model.exportProgress == 1)
        #expect(!model.hasSaved)
        #expect(!model.canCancel)
        model.cancel()
        #expect(model.state == .saving)
        #expect(model.start(video: video, preview: preview) == nil)
        reply.resume()
        await operation.wait()
        #expect(model.hasSaved)
        #expect(!model.isBusy)
        #expect(model.start(video: video, preview: preview) == nil)
    }

    @Test("A render error releases the partial MP4 before the operation completes")
    func failedRenderCleanup() async throws {
        let partials = SavedFiles()
        let steps = ExportSteps(
            render: { _ in
                let file = try await ExportedVideo()
                defer { withExtendedLifetime(file) {} }

                try Data([1]).write(to: file.url)
                await partials.record(file.url)
                #expect(FileManager.default.fileExists(atPath: file.url.path(percentEncoded: false)))
                throw VideoExportError.unsupportedExport
            },
            write: { _ in Issue.record("A partial render reached Photos") }
        )
        let model = VideoExportViewModel(exporter: steps, library: steps)
        let operation = try #require(model.start(video: video, preview: preview))
        await operation.wait()

        #expect(model.state == .failed(nil))
        let urls = await partials.urls
        let url = try #require(urls.first)
        #expect(!FileManager.default.fileExists(atPath: url.path(percentEncoded: false)))
        let directory = url.deletingLastPathComponent()
        #expect(!FileManager.default.fileExists(atPath: directory.path(percentEncoded: false)))
    }

    @Test("A failed Photos write releases the MP4 without requiring a retry")
    func failedSaveCleanup() async throws {
        let attempts = SavedFiles()
        let steps = ExportSteps(
            render: { _ in
                let file = try await ExportedVideo()
                try Data([2]).write(to: file.url)
                return file
            },
            write: { file in
                await attempts.record(file.url)
                #expect(FileManager.default.fileExists(atPath: file.url.path(percentEncoded: false)))
                throw CocoaError(.fileWriteOutOfSpace)
            }
        )
        let model = VideoExportViewModel(exporter: steps, library: steps)
        let operation = try #require(model.start(video: video, preview: preview))
        await operation.wait()

        #expect(model.state == .failed(.storageFull))
        let urls = await attempts.urls
        let url = try #require(urls.first)
        #expect(!FileManager.default.fileExists(atPath: url.path(percentEncoded: false)))
        let directory = url.deletingLastPathComponent()
        #expect(!FileManager.default.fileExists(atPath: directory.path(percentEncoded: false)))
    }

    @Test("Leaving the app during an export explains the failure, whatever the error says")
    func leftForeground() async throws {
        let gate = AsyncStream<CheckedContinuation<Void, Never>>.makeStream()
        let steps = ExportSteps(render: { _ in
            await withCheckedContinuation { reply in
                gate.continuation.yield(reply)
            }
            throw VideoExportError.unsupportedExport
        })
        var iterator = gate.stream.makeAsyncIterator()
        let model = VideoExportViewModel(exporter: steps, library: steps)

        for leavesApp in [true, false] {
            let operation = try #require(model.start(video: video, preview: preview))
            let replyValue = await iterator.next()
            let reply = try #require(replyValue)
            if leavesApp { model.didEnterBackground() }
            reply.resume()
            await operation.wait()

            let expected: MediaFailure? = leavesApp ? .interrupted : nil
            #expect(model.state == .failed(expected))
        }
    }

    @Test("Rendering errors do not reach Photos")
    func failedRender() async throws {
        let steps = ExportSteps(
            render: { _ in throw VideoExportError.unsupportedExport },
            write: { _ in Issue.record("No output file should exist") }
        )
        let model = VideoExportViewModel(exporter: steps, library: steps)
        let operation = try #require(model.start(video: video, preview: preview))
        await operation.wait()
        #expect(model.state == .failed(nil))
        #expect(!model.isBusy)
    }

    @Test("A failed save allows another attempt")
    func failedSave() async throws {
        let saved = SavedFiles()
        let steps = ExportSteps(write: { file in
            await saved.record(file.url)
            let attempts = await saved.urls
            if attempts.count == 1 {
                throw CocoaError(.fileWriteOutOfSpace)
            }
        })
        let model = VideoExportViewModel(exporter: steps, library: steps)
        let first = try #require(model.start(video: video, preview: preview))
        await first.wait()
        #expect(model.state == .failed(.storageFull))

        let second = try #require(model.start(video: video, preview: preview))
        await second.wait()
        #expect(model.hasSaved)
        let urls = await saved.urls
        #expect(Set(urls).count == 2)
    }
}

private actor SavedFiles {

    // MARK: - Properties

    private(set) var urls: [URL] = []

    // MARK: - Methods

    func record(_ url: URL) {
        urls.append(url)
    }
}

private nonisolated struct ExportSteps: VideoExporting, VideoSaving {

    // MARK: - Properties

    var allowed = true
    var render: @Sendable (VideoExportQuality) async throws -> ExportedVideo = { _ in
        try await ExportedVideo()
    }

    var write: @Sendable (ExportedVideo) async throws -> Void = { _ in }

    // MARK: - Methods

    @concurrent
    func requestAccess() async throws -> Bool {
        allowed
    }

    @concurrent
    func export(
        video: ImportedVideo,
        preview: ReframingPreview,
        quality: VideoExportQuality,
        progress: @escaping ExportProgress
    ) async throws -> ExportedVideo {
        await progress(0.5)
        return try await render(quality)
    }

    @concurrent
    func save(_ file: ExportedVideo) async throws {
        try await write(file)
    }
}
