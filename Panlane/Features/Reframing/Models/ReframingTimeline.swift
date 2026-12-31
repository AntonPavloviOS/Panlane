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

    // MARK: - Properties

    let start: CMTime
    let end: CMTime

    let lastObservationTime: CMTime

    // MARK: - Private Properties

    private let size: CGSize
    private let sections: [MotionSection]

    // MARK: - Computed Properties

    // Include any lead-in pan, excluding long holds between passes.
    var motionRanges: [CMTimeRange] {
        sections.map(\.motionRange)
    }

    // MARK: - Initialization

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
            guard !Task.isCancelled,
                  let section = MotionSection(segment, geometry: geometry, previous: paths.last) else {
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

    // MARK: - Methods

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

    // MARK: - Properties

    let start: CMTime
    let end: CMTime
    let lastObservationTime: CMTime

    // MARK: - Private Properties

    private let motion: CropMotion

    // MARK: - Computed Properties

    // Preserve the observation boundary, but avoid sampling a constant crop at 60 Hz.
    var motionRange: CMTimeRange {
        CMTimeRange(start: start, end: motion.isStationary ? start : lastObservationTime)
    }

    // MARK: - Initialization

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

        guard path.follow(segment, from: start, horizontal: horizontal) else { return nil }
        motion = path
    }

    // MARK: - Methods

    func position(at time: CMTime) -> CGFloat {
        motion.position(at: CGFloat(CMTimeSubtract(time, start).seconds))
    }
}

private nonisolated struct CropMotion: Sendable {

    // MARK: - Nested Types

    private struct Knot: Sendable {
        let time: CGFloat
        let position: CGFloat
        let area: CGFloat
    }

    // MARK: - Static Properties

    // Speed and acceleration are measured in crop lengths per second and per second squared.
    private static let maxSpeed: CGFloat = 1.5
    private static let maxAcceleration: CGFloat = 10
    private static let deadZone: CGFloat = 0.04
    private static let slowSpeed: CGFloat = 0.65
    private static let fastSpeed: CGFloat = 1.2
    private static let responseTime: CGFloat = 0.15
    private static let lookAhead = CMTime(value: 3, timescale: 10)

    // MARK: - Private Properties

    private let extent: CGFloat
    private let duration: CGFloat
    private let halfWindow: CGFloat
    private var knots: [Knot]

    // MARK: - Computed Properties

    var isStationary: Bool {
        knots.count == 1 || (knots.count == 2 && knots[0].position == knots[1].position)
    }

    // MARK: - Initialization

    init(initial: CGFloat, extent: CGFloat, duration: CGFloat) {
        self.extent = extent
        self.duration = duration
        halfWindow = min(Self.maxSpeed / Self.maxAcceleration, duration / 4)
        knots = [Knot(time: halfWindow, position: initial, area: 0)]
    }

    // MARK: - Methods

    // Hold on long gaps. Allow the existing speed limiter to catch up on short gaps.
    static func transitionDuration(distance: CGFloat, extent: CGFloat) -> CMTime {
        guard distance > 0 else { return .zero }
        let seconds = distance / (extent * maxSpeed) + 2 * maxSpeed / maxAcceleration
        return CMTime(seconds: Double(seconds), preferredTimescale: 60_000)
    }

    mutating func follow(_ segment: TrackingTimeline.Segment, from start: CMTime, horizontal: Bool) -> Bool {
        guard extent < 1 else { return true }
        let samples = segment.track.samples
        let selection = segment.track.selection.normalizedRect
        var lastCenter = horizontal ? selection.midX : selection.midY
        var lastTime = segment.start
        var velocity: CGFloat = 0
        var future = 0

        for index in samples.indices {
            if index.isMultiple(of: 256), Task.isCancelled { return false }
            let sample = samples[index]
            let time = sample.frameTime
            guard time < segment.end else { break }
            guard time > lastTime else { continue }
            let rect = sample.normalizedRect
            let center = horizontal ? rect.midX : rect.midY
            let elapsed = CGFloat(CMTimeSubtract(time, lastTime).seconds)
            // Filter signed velocity in real time so alternating tracking noise cancels out.
            velocity = (velocity * Self.responseTime + (center - lastCenter)) / (Self.responseTime + elapsed)
            lastTime = time
            lastCenter = center

            // The cursor only advances. Never anticipate a target across a loss boundary.
            let horizon = CMTimeAdd(time, Self.lookAhead)
            while future + 1 < samples.count, samples[future + 1].frameTime <= horizon,
                  samples[future + 1].frameTime < segment.end {
                future += 1
            }
            let lead = anticipation(in: samples, at: index, through: future, horizontal: horizontal)
            append(
                at: CMTimeSubtract(time, start),
                subject: rect,
                horizontal: horizontal,
                speed: abs(velocity) / extent,
                lead: lead
            )
        }
        return true
    }

    mutating func append(
        at offset: CMTime, subject: CGRect, horizontal: Bool, speed: CGFloat = 0, lead: CGFloat = 0
    ) {
        guard extent < 1, let previous = knots.last else { return }
        let time = knotTime(CGFloat(offset.seconds))
        let elapsed = time - previous.time
        guard elapsed > 0 else { return }

        // Smoothly narrow the tolerance with speed and reserve room for a wide subject.
        let span = horizontal ? subject.width : subject.height
        let center = horizontal ? subject.midX : subject.midY
        let speedRange = Self.fastSpeed - Self.slowSpeed
        let progress = min(1, max(0, (speed - Self.slowSpeed) / speedRange))
        let response = progress * progress * (3 - 2 * progress)
        let radius = min(extent * Self.deadZone * (1 - 0.9 * response), abs(extent - span) / 8)
        let desired = center - extent / 2
        var target = min(max(previous.position, desired - radius), desired + radius)
        if lead > 0 { target = max(target, desired + lead) }
        if lead < 0 { target = min(target, desired + lead) }
        let step = extent * Self.maxAcceleration * halfWindow * elapsed
        let limited = min(max(target, previous.position - step), previous.position + step)
        let position = min(max(0, limited), 1 - extent)
        let area = previous.area + (previous.position + position) * elapsed / 2

        // A flat run needs both endpoints. The last timestamp still limits the next step.
        let knot = Knot(time: time, position: position, area: area)
        if previous.position == position, knots.count > 1, knots[knots.count - 2].position == position {
            knots[knots.count - 1] = knot
        } else {
            knots.append(knot)
        }
    }

    func position(at seconds: CGFloat) -> CGFloat {
        guard seconds > 0, !isStationary else { return knots[0].position }
        guard seconds < duration else { return knots[knots.count - 1].position }

        // A centered moving average bounds acceleration by speed / halfWindow.
        let start = seconds - halfWindow
        let end = seconds + halfWindow
        let lower = knotIndex(at: start)

        // Subtracting two accumulated areas on a hold introduces fictitious motion.
        // A final hold continues past the last knot through the end of the smoothing window.
        let left = knots[lower]
        let upper = lower + 1
        guard upper < knots.count else { return left.position }
        let right = knots[upper]
        if left.position == right.position, end <= right.time || upper == knots.count - 1 {
            return left.position
        }

        let area = integral(at: end, from: knotIndex(at: end)) - integral(at: start, from: lower)
        return min(max(0, area / (2 * halfWindow)), 1 - extent)
    }

    // MARK: - Private Methods

    // Advance the crop only if two later observations would outrun the speed limit.
    private func anticipation(
        in samples: [TrackingSample], at index: Int, through future: Int, horizontal: Bool
    ) -> CGFloat {
        guard future >= index + 2 else { return 0 }
        let sample = samples[index]
        let rect = sample.normalizedRect
        let span = horizontal ? rect.width : rect.height
        let budget = min(extent * 0.1, (extent - span) / 4)
        guard budget > 0 else { return 0 }

        let latest = samples[future]
        let elapsed = CGFloat(CMTimeSubtract(latest.frameTime, sample.frameTime).seconds)
        guard elapsed >= Self.responseTime else { return 0 }
        let center = horizontal ? rect.midX : rect.midY
        let box = latest.normalizedRect
        let distance = (horizontal ? box.midX : box.midY) - center
        let limit = Self.maxSpeed * extent
        let requiredLead = abs(distance) - limit * elapsed
        guard requiredLead > 0 else { return 0 }

        let previous = samples[future - 1]
        let earlier = CGFloat(CMTimeSubtract(previous.frameTime, sample.frameTime).seconds)
        let other = previous.normalizedRect
        let direction: CGFloat = distance > 0 ? 1 : -1
        let confirmed = direction * ((horizontal ? other.midX : other.midY) - center) - limit * earlier
        return direction * max(0, min(requiredLead, confirmed, budget))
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

    private func knotIndex(at seconds: CGFloat) -> Int {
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

        return lower
    }

    // Integrate the piecewise linear path using precomputed trapezoid areas.
    private func integral(at seconds: CGFloat, from lower: Int) -> CGFloat {
        let upper = lower + 1
        let left = knots[lower]
        let elapsed = seconds - left.time
        let area = left.area + elapsed * left.position
        guard elapsed > 0, upper < knots.count else { return area }

        let right = knots[upper]
        let slope = (right.position - left.position) / (right.time - left.time)
        return area + slope * elapsed * elapsed / 2
    }
}
