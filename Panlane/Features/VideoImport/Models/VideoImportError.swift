//
//  VideoImportError.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import AVFoundation

nonisolated enum VideoImportError: Error, Equatable {

    // MARK: - Cases

    case unsupportedRepresentation
    case sampleVideoNotFound
    case missingVideoTrack
    case videoNotPlayable
    case invalidDuration
    case invalidDimensions

    // MARK: - Methods

    static func classify(_ error: any Error) -> Self? {
        if let error = error as? Self {
            return error
        }

        guard let error = error as? AVError else {
            return nil
        }

        switch error.code {
        case .fileFormatNotRecognized:
            return .unsupportedRepresentation

        case .fileFailedToParse:
            return .videoNotPlayable

        default:
            return nil
        }
    }
}
