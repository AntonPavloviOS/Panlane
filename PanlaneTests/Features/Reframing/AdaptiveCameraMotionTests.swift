//
//  AdaptiveCameraMotionTests.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Adaptive camera motion")
struct AdaptiveCameraMotionTests {

    // MARK: - Private Properties

    // Fraction of a 16:9 source covered by a 9:16 crop along the moving axis.
    private let extent: CGFloat = 81.0 / 256.0

    // MARK: - Tests

    @Test("Keeps a sudden sprint in frame in either direction", arguments: [24, 25, 30, 60, 120])
    func sprint(fps: Int) throws {
        let points: [(Int, CGFloat)] = stride(from: 0, through: 1800, by: 600 / fps).map { tick in
            let elapsed = min(0.7, max(0, CGFloat(tick) / 600 - 0.5))
            return (tick, 0.24 + elapsed * extent * 1.8)
        }
        let right = try makePath(points, span: 0.2)
        let left = try makePath(points.map { ($0.0, 1 - $0.1) }, span: 0.2)
        let down = try makePath(points, span: 0.2, vertical: true)
        for (tick, center) in points {
            let forward = try #require(right.normalizedCropRect(at: time(tick)))
            let reverse = try #require(left.normalizedCropRect(at: time(tick)))
            let vertical = try #require(down.normalizedCropRect(at: time(tick)))
            #expect(forward.minX <= center - 0.1)
            #expect(forward.maxX >= center + 0.1)
            #expect(abs(forward.midX + reverse.midX - 1) < 0.000001)
            #expect(abs(forward.midX - vertical.midY) < 0.000001)
        }
    }

    @Test("Preserves slow motion tolerance and reduces lag during a fast pan")
    func sustainedMotion() throws {
        func offset(at speed: CGFloat) throws -> CGFloat {
            let points: [(Int, CGFloat)] = stride(from: 0, through: 1800, by: 10).map { tick in
                let elapsed = min(1.1, max(0, CGFloat(tick) / 600 - 0.5))
                return (tick, 0.25 + elapsed * extent * speed)
            }
            let path = try makePath(points)
            let crop = try #require(path.normalizedCropRect(at: time(840)))
            let center = 0.25 + 0.9 * extent * speed
            return (center - crop.midX) / crop.width
        }
        let slow = try offset(at: 0.45)
        let fast = try offset(at: 1.2)
        #expect(abs(slow - 0.04) < 0.000001)
        #expect(abs(fast) < 0.01)
    }

    @Test("Leaves room to decelerate when the subject nearly fills the crop")
    func tightFraming() throws {
        let width = extent * 0.93
        let points: [(Int, CGFloat)] = stride(from: 0, through: 1800, by: 10).map { tick in
            let elapsed = min(1.5, max(0, CGFloat(tick) / 600 - 0.5))
            return (tick, 0.32 + elapsed * extent * 0.63)
        }
        let path = try makePath(points, span: width)
        for (tick, center) in points {
            let crop = try #require(path.normalizedCropRect(at: time(tick)))
            #expect(abs(center - crop.midX) <= (crop.width - width) / 2)
        }
    }

    @Test("Reverses without overshoot and settles after stopping")
    func reversal() throws {
        let points: [(Int, CGFloat)] = stride(from: 0, through: 1800, by: 10).map { tick in
            let progress = max(0, 1 - abs(CGFloat(tick) / 600 - 1.5))
            return (tick, 0.3 + progress * extent * 1.2)
        }
        let path = try makePath(points)
        let turn = try #require(path.normalizedCropRect(at: time(900)))
        let stop = try #require(path.normalizedCropRect(at: time(1710)))
        #expect(turn.midX > 0.65)
        #expect(abs(stop.midX - 0.3) < 0.01 * extent)
        for tick in stride(from: 1800, through: 0, by: -5) {
            let crop = try #require(path.normalizedCropRect(at: time(tick)))
            #expect(crop.midX >= 0.3 - 0.000001)
            #expect(crop.midX <= 0.3 + 1.2 * extent + 0.000001)
        }
        #expect(path.normalizedCropRect(at: time(900)) == turn)
    }

    @Test("Ignores alternating jitter and does not anticipate an isolated bad observation")
    func noise() throws {
        let points: [(Int, CGFloat)] = stride(from: 0, through: 1800, by: 10).map { tick in
            let jitter = extent * (tick.isMultiple(of: 20) ? 0.03 : -0.03)
            return (tick, tick == 0 ? 0.5 : 0.5 + jitter)
        }
        let steady = try makePath(points)
        let spike = try makePath(points.map { ($0.0, $0.0 == 600 ? 0.82 : $0.1) })
        for (tick, _) in points {
            let crop = try #require(steady.normalizedCropRect(at: time(tick)))
            #expect(abs(crop.midX - 0.5) < 0.000001)
            if tick <= 480 {
                #expect(spike.normalizedCropRect(at: time(tick)) == crop)
            }
        }
    }

    @Test("Observations at or beyond a loss boundary cannot move the camera")
    func lossBoundary() throws {
        let points = stride(from: 0, through: 1800, by: 10).map { tick in
            (tick, tick < 600 ? CGFloat(0.3) : CGFloat(0.85))
        }
        let path = try makePath(points, loss: 600)
        for (tick, _) in points {
            let crop = try #require(path.normalizedCropRect(at: time(tick)))
            #expect(abs(crop.midX - 0.3) < 0.000001)
        }
    }

    // MARK: - Private Methods

    private func makePath(
        _ points: [(Int, CGFloat)],
        span: CGFloat = 0.06,
        vertical: Bool = false,
        loss: Int? = nil
    ) throws -> ReframingTimeline {
        let samples = try points.map { tick, center in
            let origin = center - span / 2
            let rect = CGRect(x: origin, y: origin, width: span, height: span)
            return try #require(
                TrackingSample(frameTime: time(tick), normalizedRect: rect, confidence: 0.95)
            )
        }
        let first = try #require(samples.first)
        let selection = try #require(
            SubjectSelection(normalizedRect: first.normalizedRect, frameTime: first.frameTime)
        )
        let track = try #require(SubjectTrack(selection: selection, samples: samples))
        // Match the horizontal crop fraction exactly on the vertical axis.
        let size = vertical ? CGSize(width: 729, height: 4096) : CGSize(width: 1920, height: 1080)
        let geometry = try #require(ReframingGeometry(displaySize: size))
        let timeline = TrackingTimeline(
            track: track,
            end: time(loss ?? 1810),
            endReason: loss == nil ? .videoEnd : .subjectLost
        )
        return try #require(
            ReframingTimeline(tracking: timeline, geometry: geometry, videoTrackEnd: time(1810))
        )
    }

    private func time(_ tick: Int) -> CMTime {
        CMTime(value: Int64(tick), timescale: 600)
    }
}
