//
//  SubjectAppearanceTests.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
import ImageIO
import Testing

@testable import Panlane

@Suite("On-device subject matching")
struct SubjectAppearanceTests {

    // MARK: - Nested Types

    private typealias Scene = AppearanceFixture

    // MARK: - Tests

    @Test("Horizontal smoothing reads the original neighbors, including on one-pixel edges")
    func smoothing() throws {
        for (width, height) in [(1, 1), (1, 9), (8, 1), (13, 7)] {
            let input = (0 ..< (width * height)).map { index in
                AppearanceFrame.Pixel(
                    luma: UInt8(truncatingIfNeeded: index * 73),
                    blue: UInt8(truncatingIfNeeded: index * 19),
                    red: UInt8(truncatingIfNeeded: index * 127)
                )
            }
            let vertical = input.indices.map { index in
                let above = index < width ? index : index - width
                let below = index + width < input.count ? index + width : index
                return input[index].smoothed(input[above], input[below])
            }
            let expected = vertical.indices.map { index in
                let left = index % width == 0 ? index : index - 1
                let right = index % width == width - 1 ? index : index + 1
                return vertical[index].smoothed(vertical[left], vertical[right])
            }
            let frame = try #require(AppearanceFrame(width: width, height: height, pixels: input))
            #expect(frame.pixels == expected)
        }
    }

    @Test("A subject can reappear far from its last location or at a different scale")
    func relocated() throws {
        let first = try Scene.frame([12])
        let memory = try #require(SubjectAppearance(frame: first, rect: Scene.rect(12)))
        for (position, size) in [(76, 24), (104, 24), (48, 20), (48, 29)] {
            let next = try Scene.frame([position], size: size)
            let found = try #require(try memory.locate(in: next))
            let expected = Scene.rect(position, size: size)
            #expect(abs(found.midX - expected.midX) < 0.015)
            #expect(abs(found.midY - expected.midY) < 0.02)
        }
    }

    @Test("A missing subject, a distractor or two equally good matches must not restart Vision")
    func ambiguous() throws {
        let first = try Scene.frame([12])
        var memory = try #require(SubjectAppearance(frame: first, rect: Scene.rect(12)))
        let other = try Scene.frame([76], distractor: true)
        memory.update(frame: other, rect: Scene.rect(76))
        for frame in [try Scene.frame([]), other, try Scene.frame([12, 84]), try Scene.frame([13, 86])] {
            let match = try memory.locate(in: frame)
            #expect(match == nil)
        }
        let again = try memory.locate(in: Scene.frame([76]))
        #expect(again != nil)
    }

    @Test("A small colored stripe distinguishes otherwise identical patterns, even in shade")
    func similarPatterns() throws {
        let first = try Scene.striped([(12, .lime)])
        let memory = try #require(SubjectAppearance(frame: first, rect: Scene.rect(12)))
        let wrong = try Scene.striped([(78, .orange)])
        let shaded = try Scene.striped([(78, .shaded)])
        let match = try memory.locate(in: wrong)
        #expect(match == nil)
        #expect(memory.rejectsObservation(frame: wrong, rect: Scene.rect(78)))
        #expect(!memory.rejectsObservation(frame: shaded, rect: Scene.rect(78)))
        let found = try #require(try memory.locate(in: shaded))
        #expect(abs(found.midX - Scene.rect(78).midX) < 0.01)
    }

    @Test("Grayscale subjects still use their original spatial pattern")
    func grayscale() throws {
        let first = try Scene.striped([(12, .gray)])
        let memory = try #require(SubjectAppearance(frame: first, rect: Scene.rect(12)))
        let next = try Scene.striped([(78, .gray)])
        #expect(!memory.rejectsObservation(frame: next, rect: Scene.rect(78)))
        let found = try #require(try memory.locate(in: next))
        #expect(abs(found.midX - Scene.rect(78).midX) < 0.01)
    }

    @Test("An uninformative selection does not enable a full-frame search")
    func insufficientDetail() throws {
        let flat = try Scene.frame([])
        let tiny = Scene.rect(12, size: 6)
        #expect(SubjectAppearance(frame: flat, rect: Scene.rect(12)) == nil)
        #expect(SubjectAppearance(frame: flat, rect: tiny) == nil)
        #expect(SubjectAppearance(frame: flat, rect: .zero) == nil)
        #expect(AppearanceFrame(width: 3, height: 2, pixels: []) == nil)
    }

    @Test("The same encoded subject maps back to display coordinates for every camera orientation")
    func orientations() throws {
        let orientations: [CGImagePropertyOrientation] = [
            .up, .upMirrored, .left, .leftMirrored, .right, .rightMirrored, .down, .downMirrored,
        ]
        for orientation in orientations {
            let first = try Scene.frame([12], orientation: orientation)
            let next = try Scene.frame([76], orientation: orientation)
            let rect = first.displayRect(Scene.rect(12))
            let memory = try #require(SubjectAppearance(frame: first, rect: rect))
            let found = try #require(try memory.locate(in: next))
            let raw = next.encodedRect(found)
            #expect(abs(raw.midX - Scene.rect(76).midX) < 0.01)
            #expect(abs(raw.midY - Scene.rect(76).midY) < 0.01)
            if orientation == .right {
                #expect(abs(found.midX - 0.55) < 0.01)
                #expect(abs(found.midY - 0.6875) < 0.01)
            }
        }
    }

    @Test("Cancellation interrupts the search even when the frame contains no candidates")
    func cancellation() async throws {
        let first = try Scene.frame([12])
        let memory = try #require(SubjectAppearance(frame: first, rect: Scene.rect(12)))
        let blank = try Scene.frame([])
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try memory.locate(in: blank)
        }
        await #expect(throws: CancellationError.self) {
            try await task.value
        }
    }

    @Test("A range of skipped frames advances the reader without calling Vision")
    func searchOnlyRange() async throws {
        let video = try await VideoImportService().importSample(
            named: "ExportAudioTail",
            withExtension: "mp4",
            in: Bundle(for: AppearanceBundleToken.self)
        )
        let range = CMTimeRange(start: CMTime(value: 5, timescale: 25), end: CMTime(value: 25, timescale: 25))
        var seen: [CMTime] = []
        let actual = try await VideoFrameReader().readFrames(
            from: video,
            in: range,
            state: &seen,
            prepare: { seen, time, _ -> Bool? in
                seen.append(time)
                return nil
            },
            onFrame: { _, _, _ in
                Issue.record("A skipped frame reached the consumer")
            }
        )
        #expect(actual == range)
        let expected = (5 ..< 25).map { CMTime(value: Int64($0), timescale: 25) }
        #expect(seen == expected)
    }

    @Test("Read only the requested NV12 frames and find the marker one second later")
    func decodedVideo() async throws {
        let video = try await VideoImportService().importSample(
            named: "ExportAudioTail",
            withExtension: "mp4",
            in: Bundle(for: AppearanceBundleToken.self)
        )
        var frames: [AppearanceFrame] = []
        _ = try await VideoFrameReader().readFrames(
            from: video,
            in: CMTimeRange(start: .zero, end: CMTime(value: 26, timescale: 25)),
            state: &frames,
            prepare: { _, time, buffer -> AppearanceFrame? in
                guard time == .zero || time == CMTime(value: 1, timescale: 1) else { return nil }
                return AppearanceFrame(buffer: buffer, orientation: .up)
            },
            onFrame: { frames, _, frame in
                frames.append(frame)
            }
        )
        try #require(frames.count == 2)
        #expect(frames[0].width == 256)
        #expect(frames[0].height == 144)

        let rect = CGRect(x: 64.0 / 640, y: 60.0 / 360, width: 96.0 / 640, height: 96.0 / 360)
        let memory = try #require(SubjectAppearance(frame: frames[0], rect: rect))
        let match = try #require(try memory.locate(in: frames[1]))
        #expect(abs(match.midX - 0.4875) < 0.03)
        #expect(abs(match.midY - 0.30) < 0.03)
    }
}

private final class AppearanceBundleToken: NSObject {}

// A high-contrast, two-color pattern on a plain background.
nonisolated enum AppearanceFixture {

    // MARK: - Nested Types

    nonisolated enum Stripe {

        // MARK: - Cases

        case lime, orange, shaded, gray

        // MARK: - Computed Properties

        var chroma: (UInt8, UInt8) {
            switch self {
            case .lime: (76, 123)
            case .orange: (97, 177)
            case .shaded: (100, 125)
            case .gray: (128, 128)
            }
        }
    }

    // MARK: - Methods

    // Identical shapes and luminance. Only the middle band changes color.
    static func striped(_ subjects: [(Int, Stripe)]) throws -> AppearanceFrame {
        let background = AppearanceFrame.Pixel(luma: 32, blue: 128, red: 128)
        var pixels = Array(repeating: background, count: 128 * 80)
        for (position, stripe) in subjects {
            for row in 0 ..< 24 {
                let (blue, red): (UInt8, UInt8) = (8 ..< 16).contains(row) ? stripe.chroma : (128, 128)
                for column in 0 ..< 24 {
                    let lit = (row < 12) != (column < 12)
                    pixels[(24 + row) * 128 + position + column] = AppearanceFrame.Pixel(
                        luma: lit ? 200 : 60, blue: blue, red: red
                    )
                }
            }
        }
        return try #require(AppearanceFrame(width: 128, height: 80, pixels: pixels, orientation: .up))
    }

    static func rect(_ position: Int, size: Int = 24) -> CGRect {
        CGRect(x: CGFloat(position) / 128, y: 0.3, width: CGFloat(size) / 128, height: CGFloat(size) / 80)
    }

    static func frame(
        _ positions: [Int],
        size: Int = 24,
        distractor: Bool = false,
        orientation: CGImagePropertyOrientation = .up
    ) throws -> AppearanceFrame {
        let background = AppearanceFrame.Pixel(luma: 32, blue: 128, red: 128)
        var pixels = Array(repeating: background, count: 128 * 80)
        for position in positions {
            for row in 0 ..< size {
                for column in 0 ..< size {
                    let lit = (row < size / 2) != (column < size / 2)
                    pixels[(24 + row) * 128 + position + column] = AppearanceFrame.Pixel(
                        luma: lit ? 200 : 60,
                        blue: distractor ? 205 : 75,
                        red: lit ? 150 : 185
                    )
                }
            }
        }
        return try #require(AppearanceFrame(width: 128, height: 80, pixels: pixels, orientation: orientation))
    }
}
