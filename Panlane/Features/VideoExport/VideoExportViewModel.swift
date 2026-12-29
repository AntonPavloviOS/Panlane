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

    // MARK: - Nested Types

    enum State: Equatable {
        case ready
        case requestingAccess
        case exporting
        case saving
        case saved(quality: VideoExportQuality, byteCount: Int64?)
        case denied
        case failed
    }

    nonisolated struct Operation: Sendable {

        // MARK: - Private Properties

        fileprivate let task: Task<Void, Never>

        // MARK: - Methods

        func wait() async {
            await task.value
        }
    }

    // MARK: - Properties

    private(set) var state: State = .ready

    var quality: VideoExportQuality = .automatic

    // MARK: - Private Properties

    private let exporter: any VideoExporting
    private let library: any VideoSaving

    @ObservationIgnored
    private var operation: Task<Void, Never>?

    // MARK: - Computed Properties

    var hasSaved: Bool {
        if case .saved = state { return true }
        return false
    }

    var canCancel: Bool {
        state == .requestingAccess || state == .exporting
    }

    var isBusy: Bool {
        canCancel || state == .saving
    }

    // MARK: - Initialization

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

    // MARK: - Methods

    @discardableResult
    func start(video: ImportedVideo, preview: ReframingPreview) -> Operation? {
        guard !isBusy, !hasSaved else { return nil }
        let requested = quality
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
                let file = try await exporter.export(
                    video: video, preview: preview, quality: requested
                )
                try Task.checkCancellation()
                let bytes = await file.byteCount()
                try Task.checkCancellation()

                // Once the file is handed to Photos, wait for its definitive result.
                guard let self else { return }
                self.state = .saving
                try await library.save(file)
                self.state = .saved(quality: requested, byteCount: bytes)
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
