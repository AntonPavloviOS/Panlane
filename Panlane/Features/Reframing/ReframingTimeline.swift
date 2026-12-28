//
//  ReframingTimeline.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import CoreGraphics
import CoreMedia

/// A seekable crop path in normalized, display-oriented coordinates.
nonisolated struct ReframingTimeline: Sendable {

    let start: CMTime
    let end: CMTime

    let lastObservationTime: CMTime

    private let size: CGSize
    private let sections: [MotionSection]

    // Include any lead-in pan, excluding long holds between passes.
    var motionRanges: [CMTimeRange] {
        sections.map { CMTimeRange(start: $0.start, end: $0.lastObservationTime) }
    }

    /// Pass the end of the video track, excluding any trailing audio.
    init?(
        tracking: TrackingTimeline,
        geometry: ReframingGeometry,
        videoTrackEnd: CMTime
    ) {
        guard videoTrackEnd.isNumeric, tracking.end.isNumeric,
              videoTrackEnd >= tracking.end else {
            return nil
        }

        var paths: [MotionSection] = []
        for segment in tracking.segments {
            guard let section = MotionSection(segment, geometry: geometry, previous: paths.last) else {
                return nil
            }
            paths.append(section)
        }

        guard let last = paths.last else { return nil }
        sections = paths
        start = tracking.start
        end = tracking.endReason == .subjectLost ? videoTrackEnd : tracking.end
        size = geometry.normalizedCropSize
        lastObservationTime = last.lastObservationTime
    }

    func normalizedCropRect(at time: CMTime) -> CGRect? {
        guard time.isNumeric, time >= start, time < end,
              let path = sections.last(atOrBefore: time, timeOf: { $0.start }) else {
            return nil
        }

        let position = path.position(at: time)
        let origin = size.width < 1
            ? CGPoint(x: position, y: 0)
            : CGPoint(x: 0, y: position)

        return CGRect(origin: origin, size: size)
    }
}

/// Each pass ends at rest. A new one may start panning during the gap, but never
/// changes an earlier pass or interpolates an observation for an unseen subject.
private nonisolated struct MotionSection: Sendable {
    let start: CMTime
    let end: CMTime
    let lastObservationTime: CMTime
    private let motion: CropMotion

    init?(
        _ segment: TrackingTimeline.Segment,
        geometry: ReframingGeometry,
        previous: MotionSection?
    ) {
        let samples = segment.track.samples
        let selection = segment.track.selection.normalizedRect
        guard segment.start.isNumeric, segment.start >= .zero,
              segment.end.isNumeric, segment.end > segment.start,
              let initial = geometry.normalizedCropRect(for: selection),
              let last = samples.last(where: { $0.frameTime < segment.end }),
              last.frameTime >= segment.start else {
            return nil
        }

        let horizontal = initial.width < 1
        let extent = horizontal ? initial.width : initial.height
        let target = horizontal ? initial.minX : initial.minY
        let origin: CGFloat
        if let previous {
            origin = previous.position(at: previous.end)
            let lead = CropMotion.transitionDuration(distance: abs(origin - target), extent: extent)
            start = max(previous.end, CMTimeSubtract(segment.start, lead))
        } else {
            origin = target
            start = segment.start
        }

        end = segment.end
        lastObservationTime = last.frameTime
        let duration = CGFloat(CMTimeSubtract(last.frameTime, start).seconds)
        guard duration.isFinite, duration >= 0 else { return nil }

        var path = CropMotion(initial: origin, extent: extent, duration: duration)
        if start < segment.start {
            let offset = CMTimeSubtract(segment.start, start)
            path.append(at: offset, subject: selection, horizontal: horizontal)
        }

        for sample in samples where sample.frameTime > segment.start {
            guard sample.frameTime <= last.frameTime else { break }
            let offset = CMTimeSubtract(sample.frameTime, start)
            path.append(at: offset, subject: sample.normalizedRect, horizontal: horizontal)
        }
        motion = path
    }

    func position(at time: CMTime) -> CGFloat {
        motion.position(at: CGFloat(CMTimeSubtract(time, start).seconds))
    }
}

private nonisolated struct CropMotion: Sendable {

    private struct Knot: Sendable {
        let time: CGFloat
        let position: CGFloat
        let area: CGFloat
    }

    // Speed and acceleration are measured in crop lengths per second and per second squared.
    private static let maxSpeed: CGFloat = 1.5
    private static let maxAcceleration: CGFloat = 10
    private static let deadZone: CGFloat = 0.04

    // Hold on long gaps. Allow the existing speed limiter to catch up on short gaps.
    static func transitionDuration(distance: CGFloat, extent: CGFloat) -> CMTime {
        guard distance > 0 else { return .zero }
        let seconds = distance / (extent * maxSpeed) + 2 * maxSpeed / maxAcceleration
        return CMTime(seconds: Double(seconds), preferredTimescale: 60_000)
    }

    private let extent: CGFloat
    private let duration: CGFloat
    private let halfWindow: CGFloat
    private var knots: [Knot]

    init(initial: CGFloat, extent: CGFloat, duration: CGFloat) {
        self.extent = extent
        self.duration = duration
        halfWindow = min(Self.maxSpeed / Self.maxAcceleration, duration / 4)
        knots = [Knot(time: halfWindow, position: initial, area: 0)]
    }

    mutating func append(at offset: CMTime, subject: CGRect, horizontal: Bool) {
        guard extent < 1, let previous = knots.last else { return }
        let time = knotTime(CGFloat(offset.seconds))
        let elapsed = time - previous.time
        guard elapsed > 0 else { return }

        // Shrink the dead zone when the subject just fits the crop.
        let span = horizontal ? subject.width : subject.height
        let center = horizontal ? subject.midX : subject.midY
        let radius = min(extent * Self.deadZone, abs(extent - span) / 2)
        let desired = center - extent / 2
        let target = min(max(previous.position, desired - radius), desired + radius)
        let step = extent * Self.maxAcceleration * halfWindow * elapsed
        let limited = min(max(target, previous.position - step), previous.position + step)
        let position = min(max(0, limited), 1 - extent)
        let area = previous.area + (previous.position + position) * elapsed / 2

        knots.append(Knot(time: time, position: position, area: area))
    }

    // Leave a constant half-window at both ends so the camera starts and stops at rest.
    private func knotTime(_ seconds: CGFloat) -> CGFloat {
        if seconds < 2 * halfWindow {
            return halfWindow + seconds / 2
        }
        if duration - seconds < 2 * halfWindow {
            return duration - halfWindow - (duration - seconds) / 2
        }
        return seconds
    }

    func position(at seconds: CGFloat) -> CGFloat {
        guard seconds > 0, knots.count > 1 else { return knots[0].position }
        guard seconds < duration else { return knots[knots.count - 1].position }

        // A centered moving average bounds acceleration by speed / halfWindow.
        let area = integral(at: seconds + halfWindow) - integral(at: seconds - halfWindow)
        return min(max(0, area / (2 * halfWindow)), 1 - extent)
    }

    // Integrate the piecewise linear path using precomputed trapezoid areas.
    private func integral(at seconds: CGFloat) -> CGFloat {
        var lower = 0
        var upper = knots.count
        while upper - lower > 1 {
            let middle = lower + (upper - lower) / 2
            if knots[middle].time <= seconds {
                lower = middle
            } else {
                upper = middle
            }
        }

        let left = knots[lower]
        let elapsed = seconds - left.time
        let area = left.area + elapsed * left.position
        guard elapsed > 0, upper < knots.count else { return area }

        let right = knots[upper]
        let slope = (right.position - left.position) / (right.time - left.time)
        return area + slope * elapsed * elapsed / 2
    }
}
