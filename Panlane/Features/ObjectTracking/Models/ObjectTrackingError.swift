//
//  ObjectTrackingError.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreMedia

nonisolated enum ObjectTrackingError: Error, Equatable {
    case invalidSelectionTime
    case unsupportedOrientation
    case invalidObservation(at: CMTime)
    case noObservations
    case invalidTimeline
    case subjectLost(at: CMTime, partialTrack: SubjectTrack?)
}
