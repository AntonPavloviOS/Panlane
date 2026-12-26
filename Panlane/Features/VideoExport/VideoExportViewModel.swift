//
//  VideoExportViewModel.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import Observation

@MainActor
@Observable
final class VideoExportViewModel {

    enum State: Equatable {
        case ready
        case requestingAccess
        case exporting
        case saving
        case saved
        case denied
        case failed
    }

    nonisolated struct Operation: Sendable {
        fileprivate let task: Task<Void, Never>

        func wait() async {
            await task.value
        }
    }

    private(set) var state: State = .ready

    var canCancel: Bool {
        state == .requestingAccess || state == .exporting
    }

    var isBusy: Bool {
        canCancel || state == .saving
    }

    private let exporter: any VideoExporting
    private let library: any VideoSaving

    @ObservationIgnored
    private var operation: Task<Void, Never>?

    init(
        exporter: any VideoExporting = VideoExportService(),
        library: any VideoSaving = PhotoLibraryVideoSaver()
    ) {
        self.exporter = exporter
        self.library = library
    }

    deinit {
        operation?.cancel()
    }

    @discardableResult
    func start(video: ImportedVideo, preview: ReframingPreview) -> Operation? {
        guard !isBusy, state != .saved else { return nil }
        state = .requestingAccess

        let task = Task { [weak self, library, exporter] in
            defer {
                if !Task.isCancelled { self?.operation = nil }
            }

            do {
                try Task.checkCancellation()
                let allowed = try await library.requestAccess()
                try Task.checkCancellation()
                guard allowed else {
                    self?.state = .denied
                    return
                }

                self?.state = .exporting
                let file = try await exporter.export(video: video, preview: preview)
                try Task.checkCancellation()

                // Once the file is handed to Photos, wait for its definitive result.
                guard let self else { return }
                self.state = .saving
                try await library.save(file)
                self.state = .saved
            } catch {
                guard !Task.isCancelled else { return }
                self?.state = .failed
            }
        }

        operation = task
        return Operation(task: task)
    }

    func cancel() {
        guard canCancel else { return }
        operation?.cancel()
        operation = nil
        state = .ready
    }
}
