//
//  VideoOrientationMapperTests.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import ImageIO
import Testing

@testable import Panlane

@Suite("Video orientation")
struct VideoOrientationMapperTests {

    // MARK: - Tests

    @Test("Maps quarter turns")
    func rotations() {
        #expect(orientation(1, 0, 0, 1) == .up)
        #expect(orientation(0, 1, -1, 0) == .right)
        #expect(orientation(-1, 0, 0, -1) == .down)
        #expect(orientation(0, -1, 1, 0) == .left)
    }

    @Test("Maps mirrored tracks")
    func mirroredTracks() {
        #expect(orientation(-1, 0, 0, 1) == .upMirrored)
        #expect(orientation(1, 0, 0, -1) == .downMirrored)
        #expect(orientation(0, 1, 1, 0) == .leftMirrored)
        #expect(orientation(0, -1, -1, 0) == .rightMirrored)
    }

    @Test("Maps a portrait iPhone recording stored in landscape")
    func portraitRecording() {
        let transform = CGAffineTransform(
            a: 0, b: 1, c: -1, d: 0, tx: 2160, ty: 0
        )

        #expect(VideoOrientationMapper.orientation(for: transform) == .right)
    }

    @Test("Tolerates scale and rotation rounding")
    func scaleAndRounding() {
        #expect(orientation(0.000001, 2, -2, 0.000001) == .right)
    }

    @Test("Rejects unsupported or invalid transforms")
    func unsupportedTransforms() {
        #expect(orientation(1, 1, -1, 1) == nil)
        #expect(orientation(1, 0, 0.25, 1) == nil)
        #expect(orientation(0, 0, 0, 1) == nil)
        #expect(orientation(1, 0, 1, 0) == nil)
        #expect(orientation(.nan, 0, 0, 1) == nil)
    }

    // MARK: - Private Methods

    private func orientation(
        // swiftlint:disable:next identifier_name
        _ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat
    ) -> CGImagePropertyOrientation? {
        VideoOrientationMapper.orientation(
            for: CGAffineTransform(a: a, b: b, c: c, d: d, tx: 0, ty: 0)
        )
    }
}
