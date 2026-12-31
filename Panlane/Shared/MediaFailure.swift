//
//  MediaFailure.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import AVFoundation
import Foundation
import Photos

nonisolated enum MediaFailure: Equatable, Sendable {

    // MARK: - Cases

    case storageFull
    case interrupted

    // MARK: - Initialization

    init?(_ error: any Error, leftForeground: Bool = false) {
        switch error {
        case CocoaError.fileWriteOutOfSpace, POSIXError.ENOSPC,
             AVError.diskFull, PHPhotosError.notEnoughSpace:
            self = .storageFull

        case AVError.operationInterrupted, PHPhotosError.operationInterrupted:
            self = .interrupted

        default:
            if let cause = (error as NSError).userInfo[NSUnderlyingErrorKey] as? NSError {
                self.init(cause, leftForeground: leftForeground)
            } else if leftForeground {
                self = .interrupted
            } else {
                return nil
            }
        }
    }
}

// MARK: - Message

@MainActor
extension MediaFailure {
    var message: LocalizedStringResource {
        switch self {
        case .storageFull: .mediaFailureStorageFull
        case .interrupted: .mediaFailureInterrupted
        }
    }
}
