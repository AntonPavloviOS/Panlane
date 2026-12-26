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

    private let video: ImportedVideo
    private let preview: ReframingPreview

    init() throws {
        let source = ExportFixture.video()
        video = source
        preview = try ExportFixture.preview(for: source)
    }

    @Test("Denied access does not start an encoder or write to Photos")
    func denied() async throws {
        let steps = ExportSteps(
            allowed: false,
            render: {
                Issue.record("Unexpected render")
                return ExportedVideo()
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
        let gate = AsyncStream<CheckedContinuation<ExportedVideo, Never>>.makeStream()
        let saved = SavedFiles()
        let steps = ExportSteps(
            render: {
                await withCheckedContinuation { reply in
                    gate.continuation.yield(reply)
                }
            },
            write: { file in await saved.record(file.url) }
        )
        var iterator = gate.stream.makeAsyncIterator()
        let model = VideoExportViewModel(exporter: steps, library: steps)
        let first = try #require(model.start(video: video, preview: preview))
        let delayedValue = await iterator.next()
        let delayed = try #require(delayedValue)
        #expect(model.state == .exporting)
        #expect(model.canCancel)
        model.cancel()
        #expect(model.state == .ready)

        let retry = try #require(model.start(video: video, preview: preview))
        let latestValue = await iterator.next()
        let latest = try #require(latestValue)
        let expected = ExportedVideo()
        latest.resume(returning: expected)
        await retry.wait()
        delayed.resume(returning: ExportedVideo())
        await first.wait()

        #expect(model.state == .saved)
        let urls = await saved.urls
        #expect(urls == [expected.url])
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
        #expect(!model.canCancel)
        model.cancel()
        #expect(model.state == .saving)
        #expect(model.start(video: video, preview: preview) == nil)
        reply.resume()
        await operation.wait()
        #expect(model.state == .saved)
        #expect(!model.isBusy)
        #expect(model.start(video: video, preview: preview) == nil)
    }

    @Test("Rendering errors do not reach Photos")
    func failedRender() async throws {
        let steps = ExportSteps(
            render: { throw VideoExportError.unsupportedExport },
            write: { _ in Issue.record("No output file should exist") }
        )
        let model = VideoExportViewModel(exporter: steps, library: steps)
        let operation = try #require(model.start(video: video, preview: preview))
        await operation.wait()
        #expect(model.state == .failed)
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
        #expect(model.state == .failed)

        let second = try #require(model.start(video: video, preview: preview))
        await second.wait()
        #expect(model.state == .saved)
        let urls = await saved.urls
        #expect(Set(urls).count == 2)
    }
}

private actor SavedFiles {
    private(set) var urls: [URL] = []

    func record(_ url: URL) {
        urls.append(url)
    }
}

private nonisolated struct ExportSteps: VideoExporting, VideoSaving {

    var allowed = true
    var render: @Sendable () async throws -> ExportedVideo = { ExportedVideo() }
    var write: @Sendable (ExportedVideo) async throws -> Void = { _ in }

    @concurrent
    func requestAccess() async throws -> Bool {
        allowed
    }

    @concurrent
    func export(video: ImportedVideo, preview: ReframingPreview) async throws -> ExportedVideo {
        try await render()
    }

    @concurrent
    func save(_ file: ExportedVideo) async throws {
        try await write(file)
    }
}
