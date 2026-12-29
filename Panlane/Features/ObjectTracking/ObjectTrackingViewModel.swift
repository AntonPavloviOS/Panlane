//
//  ObjectTrackingViewModel.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreMedia
import Observation

@MainActor
@Observable
final class ObjectTrackingViewModel {

    // MARK: - Nested Types

    enum State {
        case idle
        case analyzing
        case ready(TrackingTimeline)
        case failed(any Error)
    }

    nonisolated struct TrackingOperation: Sendable {

        // MARK: - Private Properties

        fileprivate let task: Task<Void, Never>

        // MARK: - Computed Properties

        var isCancelled: Bool { task.isCancelled }

        // MARK: - Methods

        func wait() async {
            await task.value
        }
    }

    // MARK: - Properties

    private(set) var state: State = .idle

    // MARK: - Private Properties

    private let service: any ObjectTracking

    @ObservationIgnored
    private var trackingTask: Task<Void, Never>?

    // MARK: - Computed Properties

    var isAnalyzing: Bool {
        if case .analyzing = state { return true }
        return false
    }

    // MARK: - Initialization

    init(service: any ObjectTracking = ObjectTrackingService()) {
        self.service = service
    }

    deinit {
        trackingTask?.cancel()
    }

    // MARK: - Methods

    @discardableResult
    func startTracking(
        in video: ImportedVideo,
        from selection: SubjectSelection
    ) -> TrackingOperation {
        trackingTask?.cancel()
        state = .analyzing

        let task = Task { [weak self, service] in
            guard !Task.isCancelled else { return }

            let result: State

            do {
                let timeline = try await service.trackForward(
                    in: video,
                    from: selection
                )

                result = .ready(timeline)
            } catch ObjectTrackingError.subjectLost(
                let time,
                .some(let partial)
            ) {
                result = .ready(
                    TrackingTimeline(
                        track: partial,
                        end: time,
                        endReason: .subjectLost
                    )
                )
            } catch is CancellationError {
                result = .idle
            } catch {
                result = .failed(error)
            }

            // A cancelled service call may still return a result.
            guard !Task.isCancelled, let self else { return }

            self.trackingTask = nil
            self.state = result
        }

        trackingTask = task

        return TrackingOperation(task: task)
    }

    func reset() {
        trackingTask?.cancel()
        trackingTask = nil
        state = .idle
    }
}
