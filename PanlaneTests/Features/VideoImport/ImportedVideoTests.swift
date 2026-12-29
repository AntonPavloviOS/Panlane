//
//  ImportedVideoTests.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import CoreGraphics
import CoreMedia
import Foundation
import Testing

@testable import Panlane

@Suite("Imported Video")
struct ImportedVideoTests {

    // MARK: - Landscape

    @Test("Landscape video preserves its original dimensions")
    func landscapeVideo() {
        let size = CGSize(width: 3840, height: 2160)

        let video = makeVideo(naturalSize: size)

        #expect(video.displaySize == size)
        #expect(video.isLandscape)
    }

    // MARK: - Portrait

    @Test("Portrait video preserves its original dimensions")
    func portraitVideo() {
        let size = CGSize(width: 2160, height: 3840)

        let video = makeVideo(naturalSize: size)

        #expect(video.displaySize == size)
        #expect(!video.isLandscape)
    }

    // MARK: - Quarter Turns

    @Test(
        "A quarter turn swaps the display dimensions",
        arguments: [
            CGAffineTransform(
                a: 0, b: 1,
                c: -1, d: 0,
                tx: 2160, ty: 0
            ),
            CGAffineTransform(
                a: 0, b: -1,
                c: 1, d: 0,
                tx: 0, ty: 3840
            ),
        ]
    )
    func quarterTurnSwapsDimensions(
        _ transform: CGAffineTransform
    ) {
        let video = makeVideo(
            naturalSize: CGSize(width: 3840, height: 2160),
            preferredTransform: transform
        )

        let expectedSize = CGSize(width: 2160, height: 3840)

        #expect(video.displaySize == expectedSize)
        #expect(!video.isLandscape)
    }

    // MARK: - Half Turn

    @Test("A half turn preserves the display dimensions")
    func halfTurnPreservesDimensions() {
        let size = CGSize(width: 3840, height: 2160)

        let transform = CGAffineTransform(
            a: -1, b: 0,
            c: 0, d: -1,
            tx: 3840, ty: 2160
        )

        let video = makeVideo(
            naturalSize: size,
            preferredTransform: transform
        )

        #expect(video.displaySize == size)
        #expect(video.isLandscape)
    }

    // MARK: - Square

    @Test("Square video is not classified as landscape")
    func squareVideo() {
        let size = CGSize(width: 1080, height: 1080)

        let video = makeVideo(naturalSize: size)

        #expect(video.displaySize == size)
        #expect(!video.isLandscape)
    }

    // MARK: - Helpers

    private func makeVideo(
        naturalSize: CGSize,
        preferredTransform: CGAffineTransform = .identity
    ) -> ImportedVideo {
        ImportedVideo(
            source: .sample(
                URL(fileURLWithPath: "/test.mov")
            ),
            duration: CMTime(value: 9, timescale: 1),
            naturalSize: naturalSize,
            preferredTransform: preferredTransform,
            nominalFrameRate: 60
        )
    }
}
