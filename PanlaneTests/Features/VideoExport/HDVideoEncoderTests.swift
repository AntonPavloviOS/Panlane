//
//  HDVideoEncoderTests.swift
//  Panlane
//
//  Created by Anton on 12/27/26.
//

import AVFoundation
import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("HEVC settings for manual 720p exports")
struct HDVideoEncoderTests {

    // MARK: - Private Properties

    private let portrait = CGSize(width: 720, height: 1280)

    // MARK: - Tests

    @Test("Choose the video bitrate without changing source timestamps")
    func compressionSettings() throws {
        guard #available(iOS 26.0, *) else { return }
        let cases: [(Double, Int)] = [
            (24, 3_000_000),
            (29.97, 3_000_000),
            (30, 3_000_000),
            (30.1, 5_000_000),
            (50, 5_000_000),
            (59.97, 5_000_000),
            (60, 5_000_000),
        ]

        for (rate, bitrate) in cases {
            let duration = CMTime(seconds: 1 / rate, preferredTimescale: 120_000)
            let settings = try #require(
                HDVideoEncoder.videoSettings(
                    size: portrait, frameDuration: duration, isHDR: false, audioTrackCount: 1
                )
            )
            let options = try #require(settings[AVVideoCompressionPropertiesKey] as? [String: Int])
            #expect(options[AVVideoExpectedSourceFrameRateKey] == Int(rate.rounded()))
            #expect(options[AVVideoAverageBitRateKey] == bitrate)
            #expect(settings[AVVideoCodecKey] as? AVVideoCodecType == .hevc)
            #expect(settings[AVVideoWidthKey] as? Int == 720)
            #expect(settings[AVVideoHeightKey] as? Int == 1280)
        }
    }

    @Test("The manual 720 preset keeps its bitrate per pixel across output formats")
    func aspectRatios() throws {
        guard #available(iOS 26.0, *) else { return }
        for ratio in ReframingAspectRatio.allCases {
            let size = ratio.dimensions(forWidth: 720)
            let settings = try #require(
                HDVideoEncoder.videoSettings(
                    size: size, frameDuration: CMTime(value: 1, timescale: 60), isHDR: false, audioTrackCount: 0
                )
            )
            let options = try #require(settings[AVVideoCompressionPropertiesKey] as? [String: Int])
            #expect(settings[AVVideoHeightKey] as? Int == Int(size.height))
            #expect(options[AVVideoAverageBitRateKey] == 5_000_000 * Int(size.height) / 1280)
        }
        #expect(!eligible(size: CGSize(width: 720, height: 1000)))
    }

    @Test("Leave HDR, multiple soundtracks and unsupported timings to the export preset")
    func fallback() {
        guard #available(iOS 26.0, *) else { return }
        #expect(eligible())
        #expect(!eligible(isHDR: true))
        #expect(!eligible(audioTracks: 2))
        #expect(!eligible(frame: .invalid))
        #expect(!eligible(frame: .zero))
        #expect(!eligible(frame: CMTime(value: 10, timescale: 601)))
        #expect(!eligible(frame: CMTime(value: 1, timescale: 120)))
        #expect(!eligible(size: CGSize(width: 1280, height: 720)))
        #expect(!eligible(size: CGSize(width: 1080, height: 1920)))
    }

    // MARK: - Private Methods

    @available(iOS 26.0, *)
    private func eligible(
        size: CGSize? = nil,
        frame: CMTime = CMTime(value: 1, timescale: 60),
        isHDR: Bool = false,
        audioTracks: Int = 0
    ) -> Bool {
        HDVideoEncoder.videoSettings(
            size: size ?? portrait,
            frameDuration: frame,
            isHDR: isHDR,
            audioTrackCount: audioTracks
        ) != nil
    }
}
