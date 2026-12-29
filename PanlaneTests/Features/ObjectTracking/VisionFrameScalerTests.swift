//
//  VisionFrameScalerTests.swift
//  PanlaneTests
//
//  Created by Anton on 12/28/26.
//

import CoreVideo
import Foundation
import Testing

@testable import Panlane

@Suite("Vision tracking resolution", .serialized)
struct VisionFrameScalerTests {

    // MARK: - Private Properties

    private let landscape = CGSize(width: 3840, height: 2160)

    // MARK: - Tests

    @Test("Keep smaller sources and non-UHD geometries on the original path")
    func nativeInput() throws {
        for size in [
            CGSize(width: 1920, height: 1080),
            CGSize(width: 1080, height: 1920),
            CGSize(width: 1280, height: 720),
            CGSize(width: 4096, height: 2160),
            CGSize(width: 3840, height: 1600),
        ] {
            let scaler = try VisionFrameScaler(naturalSize: size)
            #expect(scaler == nil)
        }
    }

    @Test("Halve encoded dimensions and preserve the full image in either orientation")
    func fullFrame() throws {
        for size in [landscape, CGSize(width: 2160, height: 3840)] {
            let scaler = try #require(try VisionFrameScaler(naturalSize: size))
            let source = try makeBuffer(size: size)
            try paint(source, offset: 0)
            let first = try scaler.scale(source)
            #expect(CVPixelBufferGetWidth(first) == Int(size.width) / 2)
            #expect(CVPixelBufferGetHeight(first) == Int(size.height) / 2)
            #expect(CVPixelBufferGetPixelFormatType(first) == CVPixelBufferGetPixelFormatType(source))
            #expect(CVPixelBufferGetPlaneCount(first) == 2)
            #expect(CVPixelBufferGetWidth(source) == Int(size.width))
            #expect(CVPixelBufferGetHeight(source) == Int(size.height))
            try checkPattern(source, offset: 0)

            try paint(source, offset: 24)
            let second = try scaler.scale(source)
            #expect(first !== second)
            try checkPattern(first, offset: 0)
            try checkPattern(second, offset: 24)
        }
    }

    @Test("Reject a mismatched raster or color range before feeding Vision")
    func invalidInput() throws {
        let scaler = try #require(try VisionFrameScaler(naturalSize: landscape))
        let smaller = try makeBuffer(size: CGSize(width: 1920, height: 1080))
        let full = try makeBuffer(size: landscape, format: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)
        for frame in [smaller, full] {
            #expect(throws: VisionFrameScaler.Failure.self) {
                _ = try scaler.scale(frame)
            }
        }
    }

    @Test("Retained buffers cannot cause unbounded pool growth")
    func boundedPool() throws {
        let scaler = try #require(try VisionFrameScaler(naturalSize: landscape))
        let source = try makeBuffer(size: landscape)
        try paint(source, offset: 0)
        let held = try (0 ..< 3).map { _ in try scaler.scale(source) }
        _ = withExtendedLifetime(held) {
            #expect(throws: VisionFrameScaler.Failure.self) {
                _ = try scaler.scale(source)
            }
        }
    }

    @Test("Retry at native resolution only for scaling failures")
    func fallback() async throws {
        let (modes, continuation) = AsyncStream<Bool>.makeStream()
        try await VisionFrameScaler.withFallback(for: landscape) { scaler in
            continuation.yield(scaler != nil)
            if scaler != nil { throw VisionFrameScaler.Failure() }
        }
        continuation.finish()
        var attempts: [Bool] = []
        for await scaled in modes {
            attempts.append(scaled)
        }
        #expect(attempts == [true, false])

        await #expect(throws: CancellationError.self) {
            try await VisionFrameScaler.withFallback(for: landscape) { scaler in
                if scaler != nil { throw CancellationError() }
            }
        }
    }
}

// MARK: - NV12 test frames

extension VisionFrameScalerTests {
    private func makeBuffer(
        size: CGSize,
        format: OSType = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
    ) throws -> CVPixelBuffer {
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any]()]
        var buffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            nil, Int(size.width), Int(size.height), format, attributes as CFDictionary, &buffer
        )
        try #require(status == kCVReturnSuccess)
        return try #require(buffer)
    }

    private func paint(_ buffer: CVPixelBuffer, offset: Int32) throws {
        let status = CVPixelBufferLockBaseAddress(buffer, [])
        try #require(status == kCVReturnSuccess)
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        let luma = try #require(CVPixelBufferGetBaseAddressOfPlane(buffer, 0))
        let chroma = try #require(CVPixelBufferGetBaseAddressOfPlane(buffer, 1))
        let height = CVPixelBufferGetHeight(buffer)
        let half = CVPixelBufferGetWidth(buffer) / 2
        let stride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        for row in 0 ..< height {
            let value: Int32 = (row < height / 2 ? 32 : 144) + offset
            let start = luma.advanced(by: row * stride)
            memset(start, value, half)
            memset(start.advanced(by: half), value + 48, half)
        }
        let colorStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1)
        memset(chroma, 128, colorStride * CVPixelBufferGetHeightOfPlane(buffer, 1))
    }

    private func checkPattern(_ buffer: CVPixelBuffer, offset: Int) throws {
        let status = CVPixelBufferLockBaseAddress(buffer, .readOnly)
        try #require(status == kCVReturnSuccess)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }

        let luma = try #require(CVPixelBufferGetBaseAddressOfPlane(buffer, 0))
        let stride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        for row in [height / 4, 3 * height / 4] {
            for column in [width / 4, 3 * width / 4] {
                let value = luma.load(fromByteOffset: row * stride + column, as: UInt8.self)
                let expected = (row < height / 2 ? 32 : 144) + (column < width / 2 ? 0 : 48) + offset
                #expect(abs(Int(value) - expected) <= 3)
            }
        }
    }
}
