//
//  TrackingTimeline.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia

nonisolated struct TrackingTimeline: Equatable, Sendable {

    // MARK: - Nested Types

    enum EndReason: Equatable, Sendable {
        case videoEnd
        case subjectLost
    }

    /// One forward pass. An end time always belongs to the next interval.
    nonisolated struct Segment: Equatable, Sendable {

        // MARK: - Properties

        let track: SubjectTrack
        let end: CMTime

        // MARK: - Computed Properties

        var start: CMTime { track.selection.frameTime }

        var isValid: Bool {
            guard let first = track.samples.first, let last = track.samples.last else {
                return false
            }
            return start.isNumeric && start >= .zero && end.isNumeric &&
                first.frameTime >= start && last.frameTime < end
        }
    }

    // MARK: - Properties

    // A timeline starts with one segment and only grows by validated appends.
    private(set) var segments: [Segment]
    private(set) var endReason: EndReason

    // MARK: - Computed Properties

    var start: CMTime { segments[0].start }
    var end: CMTime { segments[segments.count - 1].end }

    /// The latest forward pass. Use segments for the whole history.
    var track: SubjectTrack { segments[segments.count - 1].track }

    // MARK: - Initialization

    init(
        track: SubjectTrack,
        end: CMTime,
        endReason: EndReason = .videoEnd
    ) {
        segments = [Segment(track: track, end: end)]
        self.endReason = endReason
    }

    // MARK: - Methods

    func appending(_ next: TrackingTimeline) throws -> Self {
        guard endReason == .subjectLost, segments[segments.count - 1].isValid,
              next.segments.count == 1, let segment = next.segments.first,
              segment.isValid, segment.start >= end else {
            throw ObjectTrackingError.invalidTimeline
        }

        var result = self
        result.segments.append(segment)
        result.endReason = next.endReason
        return result
    }

    // Never stretch a box across a gap, even if the camera is already panning.
    func rect(at time: CMTime) -> CGRect? {
        guard time.isNumeric,
              let segment = segments.last(atOrBefore: time, timeOf: { $0.start }),
              segment.end.isNumeric, time < segment.end else {
            return nil
        }

        let sample = segment.track.samples.last(atOrBefore: time, timeOf: { $0.frameTime })
        return sample?.normalizedRect ?? segment.track.selection.normalizedRect
    }
}

extension Array {
    /// Binary search in ascending presentation time. Playback can seek in either direction.
    nonisolated func last(atOrBefore time: CMTime, timeOf: (Element) -> CMTime) -> Element? {
        var low = 0
        var high = count

        while low < high {
            let middle = low + (high - low) / 2
            if timeOf(self[middle]) <= time {
                low = middle + 1
            } else {
                high = middle
            }
        }

        return low > 0 ? self[low - 1] : nil
    }
}
