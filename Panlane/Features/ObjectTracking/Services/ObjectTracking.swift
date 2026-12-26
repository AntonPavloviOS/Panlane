//
//  ObjectTracking.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

nonisolated protocol ObjectTracking: Sendable {
    @concurrent
    func trackForward(
        in video: ImportedVideo,
        from selection: SubjectSelection
    ) async throws -> TrackingTimeline
}
