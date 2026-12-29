//
//  VideoImportViewModelTests.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import AVFoundation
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

// MARK: - Retry

@MainActor
extension VideoImportViewModelTests {

    // MARK: - Tests

    @Test("Retry imports the same video after a temporary failure")
    func retryImportsSameVideo() async throws {
        let context = try await makeRetryableFailure()
        let viewModel = context.viewModel
        let service = context.service
        let item = context.item

        let operation = try #require(viewModel.retry())

        await operation.wait()

        let requests = await service.requests

        #expect(requests == [item, item])
        #expect(viewModel.state.readyVideo != nil)
        #expect(!viewModel.canRetry)
    }

    @Test(
        "Retry is unavailable for permanent import errors",
        arguments: [
            VideoImportError.unsupportedRepresentation,
            .sampleVideoNotFound,
            .missingVideoTrack,
            .videoNotPlayable,
            .invalidDuration,
            .invalidDimensions,
        ]
    )
    func retryUnavailableForInvalidVideo(
        _ error: VideoImportError
    ) async {
        let service = VideoImportServiceStub(
            result: .failure(error)
        )

        let viewModel = VideoImportViewModel(service: service)
        let item = PhotosPickerItem(itemIdentifier: "invalid-video")

        await viewModel.importVideo(from: item).wait()

        guard case .failed(let receivedError) = viewModel.state else {
            Issue.record("Expected the video import to fail.")
            return
        }

        #expect((receivedError as? VideoImportError) == error)
        #expect(!viewModel.canRetry)
        #expect(viewModel.retry() == nil)
    }

    @Test("Reset clears the pending retry")
    func resetClearsRetry() async throws {
        let viewModel = try await makeRetryableFailure().viewModel

        viewModel.reset()

        #expect(viewModel.state.isIdle)
        #expect(!viewModel.canRetry)
        #expect(viewModel.retry() == nil)
    }

    @Test("Retry is unavailable while importing")
    func retryUnavailableWhileImporting() async throws {
        let context = try await makeRetryableFailure()
        let viewModel = context.viewModel
        let service = context.service

        let operation = try #require(viewModel.retry())

        #expect(viewModel.isImporting)
        #expect(!viewModel.canRetry)
        #expect(viewModel.retry() == nil)

        await operation.wait()

        let requests = await service.requests

        #expect(requests.count == 2)
        #expect(!operation.isCancelled)
        #expect(viewModel.state.readyVideo != nil)
    }

    @Test("A successful import of another video clears the previous retry")
    func retryUnavailableAfterSuccess() async throws {
        let context = try await makeRetryableFailure()
        let viewModel = context.viewModel
        let service = context.service
        let firstItem = context.item

        let secondItem = PhotosPickerItem(
            itemIdentifier: "second-video"
        )

        await viewModel.importVideo(from: secondItem).wait()

        let requests = await service.requests

        #expect(requests == [firstItem, secondItem])
        #expect(viewModel.state.readyVideo != nil)
        #expect(!viewModel.canRetry)
        #expect(viewModel.retry() == nil)
    }

    // MARK: - AVFoundation Errors

    @Test(
        "Permanent AVFoundation errors disable retry",
        arguments: [
            (
                AVError.Code.fileFormatNotRecognized,
                VideoImportError.unsupportedRepresentation
            ),
            (
                AVError.Code.fileFailedToParse,
                VideoImportError.videoNotPlayable
            ),
        ]
    )
    func permanentAVErrorsDisableRetry(
        _ code: AVError.Code,
        _ expectedError: VideoImportError
    ) async {
        let error = NSError(
            domain: AVError.errorDomain,
            code: code.rawValue
        )

        let service = VideoImportServiceStub(
            result: .failure(error)
        )

        let viewModel = VideoImportViewModel(service: service)

        await viewModel.importVideo(from: makePickerItem()).wait()

        guard case .failed(let receivedError) = viewModel.state else {
            Issue.record("Expected the video import to fail.")
            return
        }

        #expect((receivedError as? AVError)?.code == code)
        #expect(VideoImportError.classify(receivedError) == expectedError)
        #expect(!viewModel.canRetry)
        #expect(viewModel.retry() == nil)
    }

    @Test("A media services reset allows retry")
    func mediaServicesResetAllowsRetry() async throws {
        let error = NSError(
            domain: AVError.errorDomain,
            code: AVError.Code.mediaServicesWereReset.rawValue
        )

        let service = VideoImportServiceStub(
            result: .failure(error)
        )

        let viewModel = VideoImportViewModel(service: service)

        await viewModel.importVideo(from: makePickerItem()).wait()

        #expect(VideoImportError.classify(error) == nil)

        try #require(viewModel.canRetry)

        let operation = try #require(viewModel.retry())

        await operation.wait()

        #expect(viewModel.canRetry)
    }

    // MARK: - Nested Types

    private struct RetryContext {
        let viewModel: VideoImportViewModel
        let service: RetryVideoImportService
        let item: PhotosPickerItem
    }

    // MARK: - Private Methods

    private func makeRetryableFailure() async throws -> RetryContext {
        let service = RetryVideoImportService(
            video: makeVideo(named: "retry.mov")
        )
        let viewModel = VideoImportViewModel(service: service)
        let item = PhotosPickerItem(itemIdentifier: "first-video")

        await viewModel.importVideo(from: item).wait()

        try #require(viewModel.canRetry)

        return RetryContext(
            viewModel: viewModel,
            service: service,
            item: item
        )
    }
}
