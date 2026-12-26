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

    private let size: CGSize
    private let motion: CropMotion

    /// Pass the end of the video track, excluding any trailing audio.
    init?(
        tracking: TrackingTimeline,
        geometry: ReframingGeometry,
        videoTrackEnd: CMTime
    ) {
        let samples = tracking.track.samples
        let selection = tracking.track.selection
        guard tracking.start.isNumeric, tracking.start >= .zero,
              tracking.end.isNumeric, tracking.end > tracking.start,
              videoTrackEnd.isNumeric, videoTrackEnd >= tracking.end,
              let initial = geometry.normalizedCropRect(for: selection.normalizedRect),
              let last = samples.last(where: { $0.frameTime < tracking.end }),
              last.frameTime >= tracking.start else {
            return nil
        }

        start = tracking.start
        end = tracking.endReason == .subjectLost ? videoTrackEnd : tracking.end
        size = initial.size

        let duration = CGFloat(CMTimeSubtract(last.frameTime, start).seconds)
        guard duration.isFinite, duration >= 0 else { return nil }

        // The largest inscribed crop can travel along at most one axis.
        let horizontal = size.width < 1
        var path = CropMotion(
            initial: horizontal ? initial.minX : initial.minY,
            extent: horizontal ? size.width : size.height,
            duration: duration
        )

        for sample in samples where sample.frameTime > start && sample.frameTime <= last.frameTime {
            let rect = sample.normalizedRect
            path.append(
                seconds: CGFloat(CMTimeSubtract(sample.frameTime, start).seconds),
                center: horizontal ? rect.midX : rect.midY,
                span: horizontal ? rect.width : rect.height
            )
        }
        motion = path
    }

    func normalizedCropRect(at time: CMTime) -> CGRect? {
        guard time.isNumeric, time >= start, time < end else { return nil }

        let position = motion.position(at: CGFloat(CMTimeSubtract(time, start).seconds))
        let origin = size.width < 1
            ? CGPoint(x: position, y: 0)
            : CGPoint(x: 0, y: position)

        return CGRect(origin: origin, size: size)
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

    mutating func append(seconds: CGFloat, center: CGFloat, span: CGFloat) {
        guard extent < 1, let previous = knots.last else { return }
        let time = knotTime(seconds)
        let elapsed = time - previous.time
        guard elapsed > 0 else { return }

        // Shrink the dead zone when the subject just fits the crop.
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
