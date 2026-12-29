//
//  ReframingGeometryTests.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreGraphics
import Testing

@testable import Panlane

@Suite("Reframing geometry")
struct ReframingGeometryTests {

    @Test("Follows the subject horizontally without zooming")
    func landscape() throws {
        let geometry = try #require(
            ReframingGeometry(displaySize: CGSize(width: 4096, height: 2160))
        )
        let small = CGRect(x: 0.5, y: 0, width: 0.25, height: 0.25)
        let large = CGRect(x: 0.25, y: 0, width: 0.75, height: 1)
        let crop = try #require(geometry.normalizedCropRect(for: small))

        #expect(abs(crop.width * 4096 - 1215) < 0.000001)
        #expect(crop.height == 1)
        #expect(crop.midX == small.midX)
        #expect(crop.minY == 0)
        #expect(geometry.normalizedCropRect(for: large) == crop)
    }

    @Test("Centers the crop without rounding fractional pixels")
    func centeredCrop() throws {
        let geometry = try #require(
            ReframingGeometry(displaySize: CGSize(width: 1920, height: 1080))
        )
        let subject = CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)
        let crop = try #require(geometry.normalizedCropRect(for: subject))

        #expect(crop.midX == 0.5)
        #expect(abs(crop.width * 1920 - 607.5) < 0.000001)
    }

    @Test("Keeps the whole frame for a 9:16 video")
    func exactAspect() throws {
        let geometry = try #require(
            ReframingGeometry(displaySize: CGSize(width: 2160, height: 3840))
        )
        let subject = CGRect(x: 0, y: 0, width: 0.1, height: 0.1)
        let crop = try #require(geometry.normalizedCropRect(for: subject))

        #expect(crop == CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    @Test("Follows the subject vertically in a taller video")
    func tallVideo() throws {
        let geometry = try #require(
            ReframingGeometry(displaySize: CGSize(width: 2160, height: 4096))
        )
        let subject = CGRect(x: 0, y: 0.39, width: 0.1, height: 0.25)
        let crop = try #require(geometry.normalizedCropRect(for: subject))

        #expect(crop.width == 1)
        #expect(crop.height * 4096 == 3840)
        #expect(abs(crop.midY - subject.midY) < 0.000001)
    }

    @Test(
        "Clamps both ends of the travel range",
        arguments: [
            CGSize(width: 4096, height: 2160),
            CGSize(width: 1080, height: 1080),
            CGSize(width: 2160, height: 4096),
        ]
    )
    func edges(size: CGSize) throws {
        let geometry = try #require(ReframingGeometry(displaySize: size))
        let first = CGRect(x: 0, y: 0, width: 0.02, height: 0.02)
        let last = CGRect(x: 0.98, y: 0.98, width: 0.02, height: 0.02)
        let start = try #require(geometry.normalizedCropRect(for: first))
        let end = try #require(geometry.normalizedCropRect(for: last))

        #expect(start.origin == .zero)
        #expect(end.maxX == 1)
        #expect(end.maxY == 1)
        #expect(start.size == end.size)
        #expect(start.contains(first))
        #expect(end.contains(last))
    }

    @Test(
        "Rejects invalid display sizes",
        arguments: [
            CGSize.zero,
            CGSize(width: -1, height: 1080),
            CGSize(width: 1920, height: 0),
            CGSize(width: CGFloat.nan, height: 1080),
            CGSize(width: 1920, height: CGFloat.infinity),
        ]
    )
    func invalidSize(size: CGSize) {
        #expect(ReframingGeometry(displaySize: size) == nil)
    }

    @Test("Returns no target for missing or invalid observations")
    func invalidSubject() throws {
        let geometry = try #require(
            ReframingGeometry(displaySize: CGSize(width: 1920, height: 1080))
        )
        let outside = CGRect(x: 0.9, y: 0, width: 0.2, height: 0.5)
        let negative = CGRect(x: 0.5, y: 0, width: -0.1, height: 0.5)

        #expect(geometry.normalizedCropRect(for: nil) == nil)
        #expect(geometry.normalizedCropRect(for: .zero) == nil)
        #expect(geometry.normalizedCropRect(for: outside) == nil)
        #expect(geometry.normalizedCropRect(for: negative) == nil)
    }
}
