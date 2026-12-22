//
//  VideoImportError.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

nonisolated enum VideoImportError: Error, Equatable {
    case unsupportedRepresentation
    case sampleVideoNotFound
    case missingVideoTrack
    case videoNotPlayable
    case invalidDuration
    case invalidDimensions
}
