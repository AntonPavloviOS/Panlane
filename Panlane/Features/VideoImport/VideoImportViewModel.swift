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

    func importVideo(from item: PhotosPickerItem) {
        importTask?.cancel()

        state = .importing

        importTask = Task { [weak self, service] in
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
    }

    func reset() {
        importTask?.cancel()
        importTask = nil
        state = .idle
    }
}
