//
//  ReframingTimelineTests.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Smooth reframing")
struct ReframingTimelineTests {

    // MARK: - Tests

    @Test("Ignores jitter but follows sustained movement")
    func deadZone() throws {
        let path = try makePath([
            (0, 0.5), (100, 0.51), (250, 0.49), (400, 0.5),
            (800, 0.7), (1200, 0.7),
        ])

        for tick in stride(from: 0, through: 300, by: 10) {
            let crop = try #require(path.normalizedCropRect(at: time(tick)))
            #expect(abs(crop.midX - 0.5) < 0.000001)
        }
        let last = try #require(path.normalizedCropRect(at: time(1200)))
        #expect(last.midX > 0.68)
        #expect(last.midX <= 0.7)
    }

    @Test("Uses elapsed time across frame rates", arguments: [24, 25, 30, 60])
    func frameRates(fps: Int) throws {
        let points: [(Int, CGFloat)] = (0 ... (2 * fps)).map { frame in
            let seconds = CGFloat(frame) / CGFloat(fps)
            return (frame * 600 / fps, 0.3 + 0.2 * seconds)
        }
        let path = try makePath(points)

        for tick in stride(from: 300, through: 900, by: 25) {
            let crop = try #require(path.normalizedCropRect(at: time(tick)))
            let center = 0.3 + 0.2 * CGFloat(tick) / 600
            #expect(abs(crop.midX - (center - crop.width * 0.04)) < 0.000001)
        }
    }

    @Test("Bounds speed and acceleration through a sudden reversal")
    func reversal() throws {
        let points = stride(from: 0, through: 1200, by: 20).map { tick in
            (tick, (60 ..< 600).contains(tick) ? CGFloat(0.95) : CGFloat(0.05))
        }
        let path = try makePath(points)
        var previous = try #require(path.normalizedCropRect(at: .zero))
        var velocity: CGFloat = 0
        var peakSpeed: CGFloat = 0
        var peakAcceleration: CGFloat = 0

        for tick in stride(from: 5, through: 1210, by: 5) {
            let crop = try #require(path.normalizedCropRect(at: time(tick)))
            let speed = (crop.minX - previous.minX) * 120 / crop.width
            peakSpeed = max(peakSpeed, abs(speed))
            peakAcceleration = max(peakAcceleration, abs(speed - velocity) * 120)
            #expect(crop.minX >= 0 && crop.maxX <= 1)
            #expect(crop.size == previous.size)
            velocity = speed
            previous = crop
        }

        #expect(peakSpeed > 1)
        #expect(peakSpeed <= 1.500001)
        #expect(peakAcceleration <= 10.000001)
        #expect(velocity == 0)
    }

    @Test("Seeking and replay reproduce the same crop at an irregular timestamp")
    func seeking() throws {
        let path = try makePath([(300, 0.2), (357, 0.26), (511, 0.35), (996, 0.6)])
        let initial = try #require(path.normalizedCropRect(at: time(300)))
        let middle = try #require(path.normalizedCropRect(at: time(623)))

        #expect(abs(initial.midX - 0.2) < 0.000001)
        #expect(middle.midX > initial.midX)
        #expect(path.normalizedCropRect(at: time(299)) == nil)
        #expect(path.normalizedCropRect(at: time(1260)) == nil)
        #expect(path.normalizedCropRect(at: .invalid) == nil)
        #expect(path.normalizedCropRect(at: .indefinite) == nil)
        #expect(path.normalizedCropRect(at: time(300)) == initial)
        #expect(path.normalizedCropRect(at: time(623)) == middle)
    }

    @Test("Holds the last reliable crop after loss until the video track ends")
    func loss() throws {
        let path = try makePath(
            [(0, 0.2), (300, 0.4), (600, 0.5), (620, 0.9), (900, 0.9)],
            end: 620,
            reason: .subjectLost
        )
        let held = try #require(path.normalizedCropRect(at: time(600)))

        #expect(held.midX > 0.45 && held.midX <= 0.5)
        #expect(path.normalizedCropRect(at: time(620)) == held)
        #expect(path.normalizedCropRect(at: time(1799)) == held)
        #expect(path.normalizedCropRect(at: time(1800)) == nil)
    }

    @Test("Holds a single reliable observation without dividing by zero")
    func singleSample() throws {
        let path = try makePath([(0, 0.5)], end: 1, reason: .subjectLost)
        let first = try #require(path.normalizedCropRect(at: .zero))

        #expect(first.midX == 0.5)
        #expect(path.normalizedCropRect(at: time(1200)) == first)
    }

    @Test("Starts at the manual selection when Vision needs warmup frames")
    func delayedObservation() throws {
        let track = try makeTrack([(300, 0.4), (348, 0.5), (900, 0.6)])
        let delayed = try #require(
            SubjectTrack(selection: track.selection, samples: Array(track.samples.dropFirst()))
        )
        let geometry = try #require(
            ReframingGeometry(displaySize: CGSize(width: 1920, height: 1080))
        )
        let path = try #require(
            ReframingTimeline(
                tracking: TrackingTimeline(track: delayed, end: time(960)),
                geometry: geometry,
                videoTrackEnd: time(960)
            )
        )
        let first = try #require(path.normalizedCropRect(at: time(300)))
        #expect(abs(first.midX - 0.4) < 0.000001)
    }

    @Test("Accelerates and stops within a 40 ms track")
    func shortTrack() throws {
        let path = try makePath([(0, 0.1), (24, 0.9)], end: 25, reason: .subjectLost)
        let middle = try #require(path.normalizedCropRect(at: time(12)))
        let last = try #require(path.normalizedCropRect(at: time(24)))

        #expect(middle.minX > 0 && middle.minX < last.minX)
        #expect(last.minX <= last.width * 0.002001)
        #expect(path.normalizedCropRect(at: time(25)) == last)
    }

    @Test("Keeps a native 9:16 frame fixed")
    func nativeAspect() throws {
        let path = try makePath(
            [(0, 0.1), (300, 0.9), (600, 0.3)],
            size: CGSize(width: 2160, height: 3840)
        )
        let crop = try #require(path.normalizedCropRect(at: time(300)))

        #expect(crop == CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    @Test("Moves along the vertical axis of tall videos")
    func verticalMotion() throws {
        let path = try makePath(
            [(0, 0.1), (600, 0.5), (1200, 0.9)],
            size: CGSize(width: 2160, height: 4096)
        )
        let first = try #require(path.normalizedCropRect(at: .zero))
        let middle = try #require(path.normalizedCropRect(at: time(600)))
        let last = try #require(path.normalizedCropRect(at: time(1200)))

        #expect(first.minY == 0 && last.maxY == 1)
        #expect(middle.minX == 0 && middle.width == 1)
        #expect(middle.minY > first.minY && middle.minY < last.minY)
    }

    @Test("Rejects inconsistent or invalid track bounds")
    func invalidTimes() throws {
        let track = try makeTrack([(300, 0.5)])
        let geometry = try #require(
            ReframingGeometry(displaySize: CGSize(width: 1920, height: 1080))
        )
        for end in [time(300), time(1801), CMTime.invalid] {
            let tracking = TrackingTimeline(track: track, end: end)
            let path = ReframingTimeline(
                tracking: tracking,
                geometry: geometry,
                videoTrackEnd: time(1800)
            )
            #expect(path == nil)
        }
    }

    // MARK: - Helpers

    private func makePath(
        _ points: [(Int, CGFloat)],
        size: CGSize = CGSize(width: 1920, height: 1080),
        end: Int = 1260,
        reason: TrackingTimeline.EndReason = .videoEnd
    ) throws -> ReframingTimeline {
        let geometry = try #require(ReframingGeometry(displaySize: size))
        let tracking = TrackingTimeline(
            track: try makeTrack(points),
            end: time(end),
            endReason: reason
        )
        return try #require(
            ReframingTimeline(
                tracking: tracking,
                geometry: geometry,
                videoTrackEnd: time(1800)
            )
        )
    }

    private func makeTrack(_ points: [(Int, CGFloat)]) throws -> SubjectTrack {
        let samples = try points.map { tick, center in
            let origin = center - 0.025
            let rect = CGRect(x: origin, y: origin, width: 0.05, height: 0.05)
            return try #require(
                TrackingSample(frameTime: time(tick), normalizedRect: rect, confidence: 0.9)
            )
        }
        let first = try #require(samples.first)
        let selection = try #require(
            SubjectSelection(normalizedRect: first.normalizedRect, frameTime: first.frameTime)
        )
        return try #require(SubjectTrack(selection: selection, samples: samples))
    }

    private func time(_ ticks: Int) -> CMTime {
        CMTime(value: Int64(ticks), timescale: 600)
    }
}
