//
//  VideoImportViewModelTests.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import PhotosUI
import SwiftUI
import Testing
@testable import Panlane

@MainActor
@Suite("Video Import ViewModel", .timeLimit(.minutes(1)))
struct VideoImportViewModelTests {

    // MARK: - Initial State

    @Test("Initial state is idle")
    func initialStateIsIdle() {
        let viewModel = VideoImportViewModel()

        #expect(viewModel.state.isIdle)
        #expect(!viewModel.isImporting)
    }

    // MARK: - Successful Import

    @Test("Successful import makes the video available")
    func successfulImport() async throws {
        let video = makeVideo()

        let service = VideoImportServiceStub(
            result: .success(video)
        )

        let viewModel = VideoImportViewModel(service: service)

        let operation = viewModel.importVideo(
            from: makePickerItem()
        )

        #expect(viewModel.isImporting)

        await operation.wait()

        #expect(!viewModel.isImporting)

        let importedVideo = try #require(
            viewModel.state.readyVideo
        )

        #expect(importedVideo.url == video.url)
        #expect(importedVideo.duration == video.duration)
        #expect(importedVideo.naturalSize == video.naturalSize)
        #expect(importedVideo.preferredTransform == video.preferredTransform)
        #expect(importedVideo.nominalFrameRate == video.nominalFrameRate)
    }

    // MARK: - Failed Import

    @Test("Failed import preserves the original error")
    func failedImport() async {
        let expectedError = VideoImportError.missingVideoTrack

        let service = VideoImportServiceStub(
            result: .failure(expectedError)
        )

        let viewModel = VideoImportViewModel(service: service)

        let operation = viewModel.importVideo(
            from: makePickerItem()
        )

        await operation.wait()

        #expect(!viewModel.isImporting)

        guard case .failed(let error) = viewModel.state else {
            Issue.record("Expected failed state")
            return
        }

        #expect((error as? VideoImportError) == expectedError)
    }

    // MARK: - Cancellation

    @Test("Cancellation error restores idle state")
    func cancellationRestoresIdleState() async {
        let service = VideoImportServiceStub(
            result: .failure(CancellationError())
        )

        let viewModel = VideoImportViewModel(service: service)

        let operation = viewModel.importVideo(
            from: makePickerItem()
        )

        await operation.wait()

        #expect(viewModel.state.isIdle)
        #expect(!viewModel.isImporting)
    }

    // MARK: - Reset

    @Test("Reset immediately restores idle state")
    func resetRestoresIdleState() async {
        let service = VideoImportServiceStub(
            result: .success(makeVideo())
        )

        let viewModel = VideoImportViewModel(service: service)

        let operation = viewModel.importVideo(
            from: makePickerItem()
        )

        #expect(viewModel.isImporting)

        viewModel.reset()

        #expect(viewModel.state.isIdle)
        #expect(!viewModel.isImporting)

        await operation.wait()
    }

    // MARK: - Active Import Cancellation

    @Test("Reset cancels an active import and ignores its late result")
    func resetCancelsActiveImport() async throws {
        let service = ControlledVideoImportService()
        let viewModel = VideoImportViewModel(service: service)

        var requests = service.requests.makeAsyncIterator()

        let operation = viewModel.importVideo(
            from: makePickerItem()
        )

        let pendingRequest = await requests.next()
        let response = try #require(pendingRequest)

        #expect(viewModel.isImporting)
        #expect(!operation.isCancelled)

        viewModel.reset()

        #expect(operation.isCancelled)
        #expect(viewModel.state.isIdle)
        #expect(!viewModel.isImporting)

        response.resume(returning: makeVideo())

        await operation.wait()

        #expect(viewModel.state.isIdle)
        #expect(!viewModel.isImporting)
    }

    // MARK: - Concurrent Imports

    @Test("Latest import wins when an earlier import finishes last")
    func latestImportWins() async throws {
        let service = ControlledVideoImportService()
        let viewModel = VideoImportViewModel(service: service)

        var requests = service.requests.makeAsyncIterator()

        let firstVideo = makeVideo(named: "first.mov")
        let secondVideo = makeVideo(named: "second.mov")

        let firstOperation = viewModel.importVideo(
            from: makePickerItem(id: "first")
        )

        let firstRequest = await requests.next()
        let firstResponse = try #require(firstRequest)

        let secondOperation = viewModel.importVideo(
            from: makePickerItem(id: "second")
        )

        guard let secondResponse = await requests.next() else {
            firstResponse.resume(returning: firstVideo)
            await firstOperation.wait()

            Issue.record("Expected a second import request")
            return
        }

        #expect(firstOperation.isCancelled)
        #expect(!secondOperation.isCancelled)
        #expect(viewModel.isImporting)

        secondResponse.resume(returning: secondVideo)

        await secondOperation.wait()

        #expect(viewModel.state.readyVideo?.url == secondVideo.url)
        #expect(!viewModel.isImporting)

        firstResponse.resume(returning: firstVideo)

        await firstOperation.wait()

        #expect(viewModel.state.readyVideo?.url == secondVideo.url)
        #expect(!viewModel.isImporting)
    }

    // MARK: - Helpers

    private func makePickerItem(
        id: String = "test-video"
    ) -> PhotosPickerItem {
        PhotosPickerItem(itemIdentifier: id)
    }

    private func makeVideo(
        named fileName: String = "test.mov"
    ) -> ImportedVideo {
        ImportedVideo(
            source: .sample(
                URL(fileURLWithPath: "/\(fileName)")
            ),
            duration: CMTime(value: 9, timescale: 1),
            naturalSize: CGSize(width: 3840, height: 2160),
            preferredTransform: .identity,
            nominalFrameRate: 60
        )
    }
}

// MARK: - State Helpers

private extension VideoImportViewModel.State {
    var isIdle: Bool {
        if case .idle = self {
            return true
        }

        return false
    }

    var readyVideo: ImportedVideo? {
        guard case .ready(let video) = self else {
            return nil
        }

        return video
    }
}
