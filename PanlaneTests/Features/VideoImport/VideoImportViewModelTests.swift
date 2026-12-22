//
//  VideoImportViewModelTests.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Observation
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

        #expect(!viewModel.isImporting)

        guard case .idle = viewModel.state else {
            Issue.record("Expected idle state")
            return
        }
    }

    // MARK: - Successful Import

    @Test("Successful import makes the video available")
    func successfulImport() async throws {
        let video = makeVideo()

        let service = VideoImportServiceStub(
            result: .success(video)
        )

        let viewModel = VideoImportViewModel(service: service)

        viewModel.importVideo(from: makePickerItem())

        try #require(viewModel.isImporting)

        try await waitForImport(in: viewModel)

        #expect(!viewModel.isImporting)

        guard case .ready(let importedVideo) = viewModel.state else {
            Issue.record("Expected ready state")
            return
        }

        #expect(importedVideo.url == video.url)
        #expect(importedVideo.duration == video.duration)
        #expect(importedVideo.naturalSize == video.naturalSize)
        #expect(importedVideo.nominalFrameRate == video.nominalFrameRate)
    }

    // MARK: - Failed Import

    @Test("Failed import preserves the original error")
    func failedImport() async throws {
        let expectedError = VideoImportError.missingVideoTrack

        let service = VideoImportServiceStub(
            result: .failure(expectedError)
        )

        let viewModel = VideoImportViewModel(service: service)

        viewModel.importVideo(from: makePickerItem())

        try await waitForImport(in: viewModel)

        #expect(!viewModel.isImporting)

        guard case .failed(let error) = viewModel.state else {
            Issue.record("Expected failed state")
            return
        }

        #expect((error as? VideoImportError) == expectedError)
    }

    // MARK: - Cancellation

    @Test("Cancellation error restores idle state")
    func cancellationRestoresIdleState() async throws {
        let service = VideoImportServiceStub(
            result: .failure(CancellationError())
        )

        let viewModel = VideoImportViewModel(service: service)

        viewModel.importVideo(from: makePickerItem())

        try await waitForImport(in: viewModel)

        #expect(!viewModel.isImporting)

        guard case .idle = viewModel.state else {
            Issue.record("Expected idle state after cancellation")
            return
        }
    }

    // MARK: - Reset

    @Test("Reset immediately restores idle state")
    func resetRestoresIdleState() {
        let service = VideoImportServiceStub(
            result: .success(makeVideo())
        )

        let viewModel = VideoImportViewModel(service: service)

        viewModel.importVideo(from: makePickerItem())

        #expect(viewModel.isImporting)

        viewModel.reset()

        #expect(!viewModel.isImporting)

        guard case .idle = viewModel.state else {
            Issue.record("Expected idle state after reset")
            return
        }
    }

    // MARK: - Helpers

    private func makePickerItem() -> PhotosPickerItem {
        PhotosPickerItem(itemIdentifier: "test-video")
    }

    private func makeVideo() -> ImportedVideo {
        ImportedVideo(
            source: .sample(URL(fileURLWithPath: "/test.mov")),
            duration: CMTime(value: 9, timescale: 1),
            naturalSize: CGSize(width: 3840, height: 2160),
            preferredTransform: .identity,
            nominalFrameRate: 60
        )
    }

    private func waitForImport(
        in viewModel: VideoImportViewModel
    ) async throws {
        let (stream, continuation) = AsyncStream<Void>.makeStream()

        defer { continuation.finish() }

        var iterator = stream.makeAsyncIterator()

        while true {
            try Task.checkCancellation()

            let isImporting = withObservationTracking {
                viewModel.isImporting
            } onChange: {
                continuation.yield(())
            }

            guard isImporting else { return }

            _ = await iterator.next()
        }
    }
}
