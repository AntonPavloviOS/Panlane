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
        fileprivate let task: Task<Void, Never>

        var isCancelled: Bool {
            task.isCancelled
        }

        func wait() async {
            await task.value
        }
    }

    // MARK: - Properties

    private(set) var state: State = .idle

    var isImporting: Bool {
        if case .importing = state {
            return true
        }

        return false
    }

    // MARK: - Dependencies

    private let service: any VideoImporting

    // MARK: - Private Properties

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
                result = .failed(error)
            }

            guard !Task.isCancelled, let self else {
                return
            }

            self.importTask = nil
            self.state = result
        }

        importTask = task

        return ImportOperation(task: task)
    }

    func reset() {
        importTask?.cancel()
        importTask = nil
        state = .idle
    }
}
