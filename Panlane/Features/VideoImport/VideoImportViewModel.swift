//
//  VideoImportViewModel.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import Observation
import PhotosUI
import SwiftUI

@MainActor
@Observable
final class VideoImportViewModel {

    // MARK: - State

    enum State {
        case idle
        case importing
        case ready(ImportedVideo)
        case failed(any Error)
    }

    // MARK: - Import Operation

    nonisolated struct ImportOperation: Sendable {

        // MARK: - Private Properties

        fileprivate let task: Task<Void, Never>

        // MARK: - Computed Properties

        var isCancelled: Bool {
            task.isCancelled
        }

        // MARK: - Methods

        func wait() async {
            await task.value
        }
    }

    // MARK: - Properties

    private(set) var state: State = .idle

    // MARK: - Computed Properties

    var isImporting: Bool {
        if case .importing = state {
            return true
        }

        return false
    }

    var canRetry: Bool {
        guard case .failed = state else {
            return false
        }

        return retryItem != nil
    }

    // MARK: - Private Properties

    private let service: any VideoImporting

    private var retryItem: PhotosPickerItem?

    @ObservationIgnored
    private var importTask: Task<Void, Never>?

    // MARK: - Lifecycle

    init(service: any VideoImporting = VideoImportService()) {
        self.service = service
    }

    deinit {
        importTask?.cancel()
    }

    // MARK: - Actions

    @discardableResult
    func importVideo(
        from item: PhotosPickerItem
    ) -> ImportOperation {
        importTask?.cancel()
        retryItem = nil

        state = .importing

        let task = Task { [weak self, service] in
            let result: State

            do {
                let video = try await service.importVideo(
                    from: item
                )

                result = .ready(video)
            } catch is CancellationError {
                result = .idle
            } catch {
                Diagnostics.record(error, during: "Import")
                result = .failed(error)
            }

            guard !Task.isCancelled, let self else {
                return
            }

            self.importTask = nil

            if case .failed(let error) = result,
               self.shouldAllowRetry(for: error) {
                self.retryItem = item
            }

            self.state = result
        }

        importTask = task

        return ImportOperation(task: task)
    }

    @discardableResult
    func retry() -> ImportOperation? {
        guard canRetry, let retryItem else {
            return nil
        }

        return importVideo(from: retryItem)
    }

    func reset() {
        importTask?.cancel()
        importTask = nil
        retryItem = nil
        state = .idle
    }

    // MARK: - Private Methods

    private func shouldAllowRetry(for error: any Error) -> Bool {
        guard let error = VideoImportError.classify(error) else {
            return true
        }

        switch error {
        case .unsupportedRepresentation,
             .sampleVideoNotFound,
             .missingVideoTrack,
             .videoNotPlayable,
             .invalidDuration,
             .invalidDimensions:
            return false
        }
    }
}
