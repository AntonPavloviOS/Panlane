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
    // swiftlint:disable:next identifier_name
    case invalidObservation(at: CMTime)
    case noObservations
    case invalidTimeline
    // swiftlint:disable:next identifier_name
    case subjectLost(at: CMTime, partialTrack: SubjectTrack?)
}
