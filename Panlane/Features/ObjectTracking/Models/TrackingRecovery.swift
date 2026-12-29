//
//  TrackingRecovery.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreMedia

/// Keep the accepted result intact until another forward pass succeeds.
nonisolated struct TrackingRecovery: Equatable, Sendable {

    // MARK: - Properties

    let original: TrackingTimeline
    let videoTrackEnd: CMTime

    // MARK: - Initialization

    init?(original: TrackingTimeline, videoTrackEnd: CMTime) {
        guard original.endReason == .subjectLost,
              original.segments.last?.isValid == true,
              videoTrackEnd.isNumeric, original.end < videoTrackEnd else {
            return nil
        }
        self.original = original
        self.videoTrackEnd = videoTrackEnd
    }

    // MARK: - Methods

    func allows(_ time: CMTime) -> Bool {
        time.isNumeric && time >= original.end && time < videoTrackEnd
    }

    func accepting(
        _ result: TrackingTimeline,
        from selection: SubjectSelection
    ) throws -> TrackingTimeline {
        guard allows(selection.frameTime), result.track.selection == selection,
              result.end.isNumeric, result.end <= videoTrackEnd,
              result.endReason == .subjectLost || result.end == videoTrackEnd else {
            throw ObjectTrackingError.invalidTimeline
        }

        return try original.appending(result)
    }
}
