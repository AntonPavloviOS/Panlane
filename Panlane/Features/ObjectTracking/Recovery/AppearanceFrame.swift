//
//  AppearanceFrame.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics
import CoreVideo
import ImageIO
import Synchronization

/// The reader prepares a frame before the tracking actor consumes it. Only request
/// a small copy when the next frame will be used for appearance analysis.
nonisolated final class AppearanceSampler: Sendable {

    // MARK: - Private Properties

    private let requested = Mutex(true)

    // MARK: - Methods

    func requestNext() {
        requested.withLock { $0 = true }
    }

    func sample(_ buffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) -> AppearanceFrame? {
        let needed = requested.withLock { pending in
            defer { pending = false }
            return pending
        }
        return needed ? AppearanceFrame(buffer: buffer, orientation: orientation) : nil
    }
}

/// Compact YCbCr samples in encoded coordinates. No decoder buffer escapes its read lock.
nonisolated struct AppearanceFrame: Sendable {

    // MARK: - Nested Types

    nonisolated struct Pixel: Sendable {

        // MARK: - Properties

        let luma: UInt8
        let blue: UInt8
        let red: UInt8

        // MARK: - Methods

        func difference(from other: Self) -> Int {
            abs(Int(luma) - Int(other.luma)) + abs(Int(blue) - Int(other.blue)) +
                abs(Int(red) - Int(other.red))
        }

        // Separable 1-2-1 filter to stabilize small shifts and compression noise.
        func smoothed(_ left: Self, _ right: Self) -> Self {
            Self(
                luma: UInt8((Int(left.luma) + 2 * Int(luma) + Int(right.luma)) / 4),
                blue: UInt8((Int(left.blue) + 2 * Int(blue) + Int(right.blue)) / 4),
                red: UInt8((Int(left.red) + 2 * Int(red) + Int(right.red)) / 4)
            )
        }
    }

    // MARK: - Properties

    let width: Int
    let height: Int
    let pixels: [Pixel]
    let orientation: CGImagePropertyOrientation

    // MARK: - Initialization

    init?(width: Int, height: Int, pixels: [Pixel], orientation: CGImagePropertyOrientation = .up) {
        guard (1 ... 256).contains(width), (1 ... 256).contains(height),
              pixels.count == width * height else { return nil }

        self.width = width
        self.height = height
        self.pixels = Self.smooth(pixels, width: width, height: height)
        self.orientation = orientation
    }

    init?(buffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) {
        let format = CVPixelBufferGetPixelFormatType(buffer)
        guard format == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange ||
            format == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
            CVPixelBufferGetPlaneCount(buffer) == 2,
            CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }

        guard let plane = CVPixelBufferGetBaseAddressOfPlane(buffer, 0),
              let chroma = CVPixelBufferGetBaseAddressOfPlane(buffer, 1) else { return nil }
        let columns = min(CVPixelBufferGetWidthOfPlane(buffer, 0) / 2, CVPixelBufferGetWidthOfPlane(buffer, 1))
        let rows = min(CVPixelBufferGetHeightOfPlane(buffer, 0) / 2, CVPixelBufferGetHeightOfPlane(buffer, 1))
        let pitch = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let colorPitch = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1)
        guard columns >= 4, rows >= 4, pitch >= columns * 2, colorPitch >= columns * 2 else {
            return nil
        }

        let side = max(256, max(columns, rows))
        let width = max(1, columns * 256 / side)
        let height = max(1, rows * 256 / side)
        let luminance = plane.assumingMemoryBound(to: UInt8.self)
        let color = chroma.assumingMemoryBound(to: UInt8.self)
        var samples: [Pixel] = []
        samples.reserveCapacity(width * height)
        for row in 0 ..< height {
            let srcY = (2 * row + 1) * rows / (2 * height)
            for column in 0 ..< width {
                let srcX = (2 * column + 1) * columns / (2 * width)
                let offset = 2 * (srcY * pitch + srcX)
                let tone = Int(luminance[offset]) + Int(luminance[offset + 1]) +
                    Int(luminance[offset + pitch]) + Int(luminance[offset + pitch + 1])
                let index = srcY * colorPitch + 2 * srcX
                samples.append(Pixel(luma: UInt8(tone / 4), blue: color[index], red: color[index + 1]))
            }
        }
        self.init(width: width, height: height, pixels: samples, orientation: orientation)
    }

    // MARK: - Methods

    // Vision reports oriented boxes in the app's top-left coordinate system.
    func encodedRect(_ rect: CGRect) -> CGRect {
        switch orientation {
        case .right: Self.map(rect, to: .left)
        case .left: Self.map(rect, to: .right)
        default: Self.map(rect, to: orientation)
        }
    }

    func displayRect(_ rect: CGRect) -> CGRect {
        Self.map(rect, to: orientation)
    }

    // MARK: - Private Methods

    private static func smooth(_ input: [Pixel], width: Int, height: Int) -> [Pixel] {
        var vertical = input
        for row in 0 ..< height {
            let above = max(0, row - 1) * width
            let below = min(height - 1, row + 1) * width
            for column in 0 ..< width {
                let index = row * width + column
                vertical[index] = input[index].smoothed(input[above + column], input[below + column])
            }
        }

        var output = vertical
        for row in 0 ..< height {
            let first = row * width
            let last = first + width - 1
            for index in first ... last {
                let left = vertical[max(first, index - 1)]
                let right = vertical[min(last, index + 1)]
                output[index] = vertical[index].smoothed(left, right)
            }
        }
        return output
    }

    private static func map(_ rect: CGRect, to orientation: CGImagePropertyOrientation) -> CGRect {
        let left = rect.minX
        let top = rect.minY
        let right = 1 - rect.maxX
        let bottom = 1 - rect.maxY
        let width = rect.width
        let height = rect.height
        switch orientation {
        case .up: return rect
        case .upMirrored: return CGRect(x: right, y: top, width: width, height: height)
        case .down: return CGRect(x: right, y: bottom, width: width, height: height)
        case .downMirrored: return CGRect(x: left, y: bottom, width: width, height: height)
        case .leftMirrored: return CGRect(x: top, y: left, width: height, height: width)
        case .right: return CGRect(x: bottom, y: left, width: height, height: width)
        case .rightMirrored: return CGRect(x: bottom, y: right, width: height, height: width)
        case .left: return CGRect(x: top, y: right, width: height, height: width)
        @unknown default: return .null
        }
    }
}
