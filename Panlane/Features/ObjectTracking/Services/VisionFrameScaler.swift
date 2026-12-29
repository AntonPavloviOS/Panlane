//
//  VisionFrameScaler.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreVideo
import Foundation
import os
import VideoToolbox

/// One transfer session per tracking pass. Scaling both axes by two keeps boxes
/// normalized in the same coordinate space. Vision still applies the orientation.
nonisolated final class VisionFrameScaler: Sendable {

    // MARK: - Nested Types

    nonisolated struct Failure: Error {}

    // MARK: - Static Properties

    private static let events = OSSignposter(
        subsystem: Bundle.main.bundleIdentifier ?? "Panlane",
        category: "PanlaneVision"
    )

    // MARK: - Private Properties

    private let width: Int
    private let height: Int
    private let transfer: OSAllocatedUnfairLock<Transfer>

    // MARK: - Initialization

    init?(naturalSize: CGSize) throws {
        guard naturalSize == CGSize(width: 3840, height: 2160) ||
            naturalSize == CGSize(width: 2160, height: 3840) else {
            return nil
        }

        width = Int(naturalSize.width)
        height = Int(naturalSize.height)

        transfer = OSAllocatedUnfairLock(
            uncheckedState: try Transfer(
                width: width / 2,
                height: height / 2
            )
        )
    }

    // MARK: - Methods

    /// Never switch dimensions inside a stateful Vision request. Only a transfer
    /// failure can restart the reader and tracker once at the original resolution.
    static func withFallback<Result: Sendable>(
        for size: CGSize,
        _ track: @Sendable (VisionFrameScaler?) async throws -> Result
    ) async throws -> Result {
        try Task.checkCancellation()
        do {
            let scaler = try VisionFrameScaler(naturalSize: size)
            let result = try await track(scaler)
            if scaler != nil { events.emitEvent("ScaledTrackingCompleted") }
            return result
        } catch is Failure {
            try Task.checkCancellation()
            events.emitEvent("NativeTrackingRetry")
            return try await track(nil)
        }
    }

    func scale(_ source: CVPixelBuffer) throws -> CVPixelBuffer {
        guard CVPixelBufferGetWidth(source) == width,
              CVPixelBufferGetHeight(source) == height,
              CVPixelBufferGetPixelFormatType(source) ==
              kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange else {
            throw Failure()
        }

        return try transfer.withLockUnchecked { resources -> CVPixelBuffer in
            var output: CVPixelBuffer?

            guard CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(
                nil,
                resources.pool,
                resources.limits,
                &output
            ) == kCVReturnSuccess, let output else {
                throw Failure()
            }

            guard VTPixelTransferSessionTransferImage(
                resources.session,
                from: source,
                to: output
            ) == noErr else {
                throw Failure()
            }

            return output
        }
    }
}

// MARK: - VideoToolbox resources

extension VisionFrameScaler {
    private nonisolated final class Transfer {

        // MARK: - Properties

        let pool: CVPixelBufferPool
        let session: VTPixelTransferSession
        let limits = [kCVPixelBufferPoolAllocationThresholdKey as String: 3] as CFDictionary

        // MARK: - Initialization

        init(width: Int, height: Int) throws {
            let attributes: [String: Any] = [
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
            ]
            var pool: CVPixelBufferPool?
            var session: VTPixelTransferSession?
            guard CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &pool) == kCVReturnSuccess,
                  let pool,
                  VTPixelTransferSessionCreate(allocator: nil, pixelTransferSessionOut: &session) == noErr,
                  let session else { throw Failure() }
            self.pool = pool
            self.session = session
        }

        deinit {
            VTPixelTransferSessionInvalidate(session)
        }
    }
}
