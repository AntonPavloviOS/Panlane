//
//  MediaFailureTests.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import AVFoundation
import Foundation
import Photos
import Testing

@testable import Panlane

@Suite("Advice after a media failure")
struct MediaFailureTests {

    // MARK: - Tests

    @Test(
        "Every storage error asks for free space",
        arguments: [
            CocoaError(.fileWriteOutOfSpace),
            POSIXError(.ENOSPC),
            AVError(.diskFull),
            PHPhotosError(.notEnoughSpace),
        ] as [any Error]
    )
    func storage(error: any Error) {
        #expect(MediaFailure(error) == .storageFull)
        #expect(MediaFailure(wrap(error)) == .storageFull)
        #expect(MediaFailure(wrap(wrap(error))) == .storageFull)
    }

    @Test(
        "Interrupted work asks to keep the app open",
        arguments: [
            AVError(.operationInterrupted),
            PHPhotosError(.operationInterrupted),
        ] as [any Error]
    )
    func interruption(error: any Error) {
        #expect(MediaFailure(error) == .interrupted)
        #expect(MediaFailure(wrap(error)) == .interrupted)
    }

    @Test("After a trip to the background any unexplained error counts as an interruption")
    func leftForeground() {
        let unexplained = VideoExportError.unsupportedExport
        #expect(MediaFailure(unexplained, leftForeground: true) == .interrupted)
        #expect(MediaFailure(wrap(unexplained), leftForeground: true) == .interrupted)
        #expect(MediaFailure(wrap(AVError(.diskFull)), leftForeground: true) == .storageFull)
    }

    @Test(
        "Other errors keep the general message",
        arguments: [
            VideoExportError.unsupportedExport,
            ObjectTrackingError.noObservations,
            AVError(.unknown),
            CocoaError(.fileNoSuchFile),
            CancellationError(),
        ] as [any Error]
    )
    func general(error: any Error) {
        #expect(MediaFailure(error) == nil)
        #expect(MediaFailure(wrap(error)) == nil)
    }

    // MARK: - Private Methods

    private func wrap(_ error: any Error) -> any Error {
        NSError(
            domain: "AVFoundationErrorDomain",
            code: -11800,
            userInfo: [NSUnderlyingErrorKey: error as NSError]
        )
    }
}
