//
//  ObjectTracking.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

typealias TrackingProgress = @MainActor @Sendable (Double) -> Void

nonisolated protocol ObjectTracking: Sendable {
    @concurrent
    func trackForward(
        in video: ImportedVideo,
        from selection: SubjectSelection,
        onProgress: TrackingProgress?
    ) async throws -> TrackingTimeline
}
