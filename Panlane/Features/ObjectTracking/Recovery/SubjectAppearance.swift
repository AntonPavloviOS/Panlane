//
//  SubjectAppearance.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics

/// An 8 by 8 spatial color pattern. Keep the original for the whole clip so
/// repeated recoveries cannot gradually replace the subject with the background.
nonisolated struct SubjectAppearance: Sendable {

    // MARK: - Nested Types

    private typealias Pixel = AppearanceFrame.Pixel

    // MARK: - Static Properties

    private static let side = 8

    // MARK: - Private Properties

    private let original: [Pixel]
    private let hue: SubjectHue?
    private let initialSize: Size
    private let limit: Int
    private var reference: [Pixel]
    private var size: Size

    // MARK: - Initialization

    init?(frame: AppearanceFrame, rect: CGRect) {
        guard let box = Window(frame: frame, rect: rect) else { return nil }
        let pixels = box.samples(in: frame)
        let mean = Pixel(
            luma: UInt8(pixels.reduce(0) { $0 + Int($1.luma) } / pixels.count),
            blue: UInt8(pixels.reduce(0) { $0 + Int($1.blue) } / pixels.count),
            red: UInt8(pixels.reduce(0) { $0 + Int($1.red) } / pixels.count)
        )
        let contrast = pixels.reduce(0) { $0 + $1.difference(from: mean) } / pixels.count
        // A flat patch is not distinctive enough to search for across a whole frame.
        guard contrast >= 20 else { return nil }
        original = pixels
        hue = SubjectHue(pixels)
        reference = pixels
        initialSize = box.size
        size = box.size
        limit = min(48, max(12, contrast * 55 / 100)) * pixels.count
    }

    // MARK: - Methods

    /// Update only from a reliable box that is still close to the original selection.
    mutating func update(frame: AppearanceFrame, rect: CGRect) {
        guard let box = Window(frame: frame, rect: rect),
              box.size.isSimilar(to: initialSize) else { return }
        let samples = box.samples(in: frame)
        var cost = 0
        for index in samples.indices {
            cost += samples[index].difference(from: original[index])
        }
        guard cost <= limit else { return }

        size = box.size
        reference = zip(original, samples).map { first, last in
            Pixel(
                luma: UInt8((Int(first.luma) + Int(last.luma)) / 2),
                blue: UInt8((Int(first.blue) + Int(last.blue)) / 2),
                red: UInt8((Int(first.red) + Int(last.red)) / 2)
            )
        }
    }

    func rejectsObservation(frame: AppearanceFrame, rect: CGRect) -> Bool {
        guard let box = Window(frame: frame, rect: rect) else { return false }
        let samples = box.samples(in: frame)
        let first = samples[0]
        return samples.allSatisfy { $0.difference(from: first) < 14 } || hue?.isMissing(in: samples) == true
    }

    /// Refine each scale before comparing. A coarse grid can otherwise favor
    /// a smaller patch over an exact match between two grid points.
    func locate(in frame: AppearanceFrame) throws -> CGRect? {
        try Task.checkCancellation()
        var matches: [Match] = []
        for percent in [100, 82, 122] {
            let scaled = size.scaled(by: percent)
            guard scaled.width <= frame.width, scaled.height <= frame.height else { continue }
            let offsets = scaled.offsets(stride: frame.width)
            let candidates = try scan(frame, size: scaled, offsets: offsets)
            guard let best = candidates.min(by: { $0.cost < $1.cost }) else { continue }
            let local = refine(best, in: frame, offsets: offsets)
            matches.append(local)

            let others = candidates.lazy.filter { $0.box.isSeparate(from: local.box) }
            if let alternate = others.min(by: { $0.cost < $1.cost }) {
                matches.append(refine(alternate, in: frame, offsets: offsets))
            }
        }

        // Apply the same identity check to the refined candidates only, before
        // deciding whether the best two scores are too close to call.
        if let hue {
            matches.removeAll { hue.isMissing(in: $0.box.samples(in: frame)) }
        }
        guard let winner = matches.min(by: { $0.cost < $1.cost }), winner.cost <= limit else { return nil }
        let margin = max(6 * original.count, winner.cost / 3)
        let ambiguous = matches.contains {
            $0.box.isSeparate(from: winner.box) && $0.cost <= winner.cost + margin
        }
        return ambiguous ? nil : winner.box.displayRect(in: frame)
    }

    // MARK: - Private Methods

    private func scan(_ frame: AppearanceFrame, size: Size, offsets: [Int]) throws -> [Match] {
        let right = frame.width - size.width
        let bottom = frame.height - size.height
        var candidates: [Match] = []
        for row in stride(from: 0, to: bottom + size.stepY, by: size.stepY) {
            try Task.checkCancellation()
            for column in stride(from: 0, to: right + size.stepX, by: size.stepX) {
                let box = Window(x: min(column, right), y: min(row, bottom), size: size)
                let score = distance(box, in: frame, offsets: offsets)
                if score <= limit * 3 / 2 {
                    candidates.append(Match(box: box, cost: score))
                }
            }
        }
        return candidates
    }

    private func distance(_ box: Window, in frame: AppearanceFrame, offsets: [Int]) -> Int {
        let base = box.y * frame.width + box.x
        var score = 0
        for index in offsets.indices {
            score += frame.pixels[base + offsets[index]].difference(from: reference[index])
            if score > limit * 3 / 2 { break }
        }
        return score
    }

    private func refine(_ match: Match, in frame: AppearanceFrame, offsets: [Int]) -> Match {
        let size = match.box.size
        var best = match
        var stepX = max(1, size.stepX / 2)
        var stepY = max(1, size.stepY / 2)
        while true {
            let origin = best.box
            for dx in [-stepX, 0, stepX] {
                for dy in [-stepY, 0, stepY] where dx != 0 || dy != 0 {
                    let box = Window(x: origin.x + dx, y: origin.y + dy, size: size)
                    guard box.x >= 0, box.y >= 0,
                          box.x + size.width <= frame.width, box.y + size.height <= frame.height else {
                        continue
                    }
                    let score = distance(box, in: frame, offsets: offsets)
                    if score < best.cost { best = Match(box: box, cost: score) }
                }
            }
            if stepX == 1 && stepY == 1 { return best }
            stepX = max(1, stepX / 2)
            stepY = max(1, stepY / 2)
        }
    }
}

// Use color only when a substantial part of the original selection has one clear hue.
// Keep this evidence fixed, even when the adaptive spatial template changes.
private nonisolated struct SubjectHue: Sendable {

    // MARK: - Nested Types

    private typealias Pixel = AppearanceFrame.Pixel

    // MARK: - Private Properties

    private let blue: Int
    private let red: Int
    private let minimumMatches: Int

    // MARK: - Initialization

    init?(_ pixels: [AppearanceFrame.Pixel]) {
        let vivid = pixels.filter { Self.chromaSquared($0) >= 32 * 32 }
        guard vivid.count >= 8 else { return nil }
        blue = vivid.reduce(0) { $0 + Int($1.blue) - 128 } / vivid.count
        red = vivid.reduce(0) { $0 + Int($1.red) - 128 } / vivid.count
        minimumMatches = vivid.count / 4
        let aligned = vivid.filter { matches($0) }
        guard aligned.count * 4 >= vivid.count * 3 else { return nil }
    }

    // MARK: - Methods

    func isMissing(in pixels: [AppearanceFrame.Pixel]) -> Bool {
        var count = 0
        for pixel in pixels where matches(pixel) {
            count += 1
            if count >= minimumMatches { return false }
        }
        return true
    }

    // MARK: - Private Methods

    private func matches(_ pixel: Pixel) -> Bool {
        // Compare directions in the Cb/Cr plane within about 34 degrees.
        // Ignore luminance and allow the subject to move into shade.
        guard Self.chromaSquared(pixel) >= 16 * 16 else { return false }
        let blueChroma = Int(pixel.blue) - 128
        let redChroma = Int(pixel.red) - 128
        let dot = blue * blueChroma + red * redChroma
        let cross = blue * redChroma - red * blueChroma
        return dot > 0 && 3 * abs(cross) <= 2 * dot
    }

    private static func chromaSquared(_ pixel: Pixel) -> Int {
        let blueChroma = Int(pixel.blue) - 128
        let redChroma = Int(pixel.red) - 128
        return blueChroma * blueChroma + redChroma * redChroma
    }
}

private extension SubjectAppearance {
    nonisolated struct Match: Sendable {
        let box: Window
        let cost: Int
    }

    nonisolated struct Size: Sendable {

        // MARK: - Properties

        let width: Int
        let height: Int

        // MARK: - Computed Properties

        var stepX: Int { max(2, width / SubjectAppearance.side) }
        var stepY: Int { max(2, height / SubjectAppearance.side) }

        // MARK: - Methods

        func scaled(by percent: Int) -> Self {
            let side = SubjectAppearance.side
            return Size(
                width: max(side, (width * percent + 50) / 100),
                height: max(side, (height * percent + 50) / 100)
            )
        }

        func isSimilar(to other: Self) -> Bool {
            min(width, other.width) * 3 >= max(width, other.width) * 2 &&
                min(height, other.height) * 3 >= max(height, other.height) * 2
        }

        func offsets(stride: Int) -> [Int] {
            let side = SubjectAppearance.side
            // Leave a small margin so background at the edge has less influence.
            return (0 ..< (side * side)).map { index in
                let column = (index % side + 1) * width / (side + 1)
                let row = (index / side + 1) * height / (side + 1)
                return row * stride + column
            }
        }
    }

    nonisolated struct Window: Sendable {

        // MARK: - Properties

        let x: Int
        let y: Int
        let size: Size

        // MARK: - Initialization

        init(x: Int, y: Int, size: Size) {
            self.x = x
            self.y = y
            self.size = size
        }

        init?(frame: AppearanceFrame, rect: CGRect) {
            let raw = frame.encodedRect(rect)
            guard raw.width > 0, raw.height > 0,
                  CGRect(x: 0, y: 0, width: 1, height: 1).contains(raw) else { return nil }
            let width = Int((raw.width * CGFloat(frame.width)).rounded())
            let height = Int((raw.height * CGFloat(frame.height)).rounded())
            guard width >= SubjectAppearance.side, height >= SubjectAppearance.side else { return nil }
            x = min(frame.width - width, Int((raw.minX * CGFloat(frame.width)).rounded()))
            y = min(frame.height - height, Int((raw.minY * CGFloat(frame.height)).rounded()))
            size = Size(width: width, height: height)
        }

        // MARK: - Methods

        func samples(in frame: AppearanceFrame) -> [AppearanceFrame.Pixel] {
            let base = y * frame.width + x
            return size.offsets(stride: frame.width).map { frame.pixels[base + $0] }
        }

        func isSeparate(from other: Self) -> Bool {
            let dx = abs((2 * x + size.width) - (2 * other.x + other.size.width))
            let dy = abs((2 * y + size.height) - (2 * other.y + other.size.height))
            return dx >= max(size.width, other.size.width) || dy >= max(size.height, other.size.height)
        }

        func displayRect(in frame: AppearanceFrame) -> CGRect {
            frame.displayRect(
                CGRect(
                    x: CGFloat(x) / CGFloat(frame.width),
                    y: CGFloat(y) / CGFloat(frame.height),
                    width: CGFloat(size.width) / CGFloat(frame.width),
                    height: CGFloat(size.height) / CGFloat(frame.height)
                )
            )
        }
    }
}
