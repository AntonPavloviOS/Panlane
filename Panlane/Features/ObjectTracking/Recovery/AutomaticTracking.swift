//
//  AutomaticTracking.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreGraphics
import CoreMedia

/// Single-pass tracking. The reader keeps advancing while Vision is suspended during a gap.
nonisolated struct AutomaticTracking: Sendable {

    // MARK: - Nested Types

    nonisolated enum Action: Equatable, Sendable {
        case track
        case skip
        case restart(SubjectSelection)
    }

    nonisolated struct PreparedFrame<Handler: Sendable>: Sendable {
        let handler: Handler
        let appearance: AppearanceFrame?
        let restart: SubjectSelection?
    }

    // MARK: - Properties

    private(set) var preparedFrames = 0
    private(set) var skippedFrames = 0

    // MARK: - Private Properties

    private let duration: CMTime
    private let warmupFrames: Int
    private var selection: SubjectSelection
    private var builder: ForwardTrackBuilder
    private var appearance: SubjectAppearance?
    private var search = SubjectSearch()
    private var previousFrameTime: CMTime?
    private var sampledAt: CMTime?
    private var previousRect: CGRect?
    private var awaitingVerification = false
    private var searchStart: CMTime?
    private var history: TrackingTimeline?

    // MARK: - Initialization

    init(selection: SubjectSelection, duration: CMTime, warmupFrames: Int) {
        self.duration = duration
        self.warmupFrames = warmupFrames
        self.selection = selection
        builder = ForwardTrackBuilder(selection: selection, warmupFrames: warmupFrames)
    }

    // MARK: - Methods

    /// Decide while the decoder owns the buffer. Only a confirmed match needs Vision again.
    mutating func prepare<Handler: Sendable>(
        at time: CMTime,
        sample: () -> AppearanceFrame?,
        makeHandler: () throws -> Handler
    ) throws -> PreparedFrame<Handler>? {
        try Task.checkCancellation()
        let needsSample = previousFrameTime.map { needsNextSample(after: $0) } ?? true
        let frame = needsSample ? sample() : nil
        previousFrameTime = time

        let restart: SubjectSelection?
        switch try action(for: frame, at: time) {
        case .skip:
            skippedFrames += 1
            return nil
        case .track:
            restart = nil
        case .restart(let subject):
            restart = subject
        }

        try Task.checkCancellation()
        let handler = try makeHandler()
        preparedFrames += 1
        return PreparedFrame(handler: handler, appearance: frame, restart: restart)
    }

    mutating func action(for frame: AppearanceFrame?, at time: CMTime) throws -> Action {
        try Task.checkCancellation()
        if let frame {
            if sampledAt == nil && appearance == nil {
                appearance = SubjectAppearance(frame: frame, rect: selection.normalizedRect)
            }
            sampledAt = time
        }

        guard searchStart != nil else { return .track }
        guard let frame, let appearance else { return .skip }
        let rect = try appearance.locate(in: frame)
        guard let match = search.observe(rect, at: time) else { return .skip }

        // Start the crop at the first match, but seed Vision on the current frame.
        selection = match.first
        builder = ForwardTrackBuilder(selection: selection, warmupFrames: warmupFrames)
        searchStart = nil
        return .restart(match.latest)
    }

    mutating func append(
        at time: CMTime,
        rect: CGRect?,
        confidence: Float,
        frame: AppearanceFrame?
    ) throws {
        // A high-confidence box can jump to a lookalike between appearance samples.
        // Withhold the jump until a sampled frame verifies the new location.
        if let rect, let appearance {
            if let frame {
                awaitingVerification = appearance.rejectsObservation(frame: frame, rect: rect)
            } else if let previousRect, !previousRect.contains(CGPoint(x: rect.midX, y: rect.midY)) {
                awaitingVerification = true
            }
            if !awaitingVerification { previousRect = rect }
        }
        do {
            try builder.append(at: time, rect: awaitingVerification ? nil : rect, confidence: confidence)
            if !awaitingVerification, confidence >= 0.75, let frame, let rect {
                appearance?.update(frame: frame, rect: rect)
            }
        } catch ObjectTrackingError.subjectLost(let cutoff, let partial) {
            guard appearance != nil else {
                throw ObjectTrackingError.subjectLost(at: cutoff, partialTrack: partial)
            }
            if let partial {
                history = try joining(partial, until: cutoff, reason: .subjectLost)
            }
            searchStart = time
            previousRect = nil
            awaitingVerification = false
            sampledAt = nil
            search = SubjectSearch()
        }
    }

    // Sample occasionally during tracking, more often after loss, then back off.
    func needsNextSample(after time: CMTime) -> Bool {
        guard let sampledAt, !awaitingVerification else { return true }
        guard appearance != nil else { return false }
        let elapsed = CMTimeSubtract(time, sampledAt).seconds
        guard let searchStart else { return elapsed >= 0.4 }
        let gap = CMTimeSubtract(time, searchStart).seconds
        return elapsed >= (gap > 3 ? 0.20 : 0.065)
    }

    func finish(at end: CMTime) throws -> TrackingTimeline {
        try Task.checkCancellation()
        guard end.isNumeric, end <= duration else { throw ObjectTrackingError.invalidTimeline }
        if searchStart != nil { return try lastReliableResult() }

        do {
            let track = try builder.finish(at: end)
            return try joining(track, until: end, reason: .videoEnd)
        } catch ObjectTrackingError.subjectLost(let cutoff, let partial) {
            guard let partial else { return try lastReliableResult() }
            return try joining(partial, until: cutoff, reason: .subjectLost)
        } catch ObjectTrackingError.noObservations {
            return try lastReliableResult()
        }
    }

    // MARK: - Private Methods

    private func lastReliableResult() throws -> TrackingTimeline {
        guard let history else { throw ObjectTrackingError.noObservations }
        return history
    }

    private func joining(
        _ track: SubjectTrack,
        until end: CMTime,
        reason: TrackingTimeline.EndReason
    ) throws -> TrackingTimeline {
        let pass = TrackingTimeline(track: track, end: end, endReason: reason)
        guard let history else { return pass }
        // Only the reader's final range gives the true video end (the asset can have extra audio).
        let upperBound = reason == .videoEnd ? end : duration
        guard let recovery = TrackingRecovery(original: history, videoTrackEnd: upperBound) else {
            throw ObjectTrackingError.invalidTimeline
        }
        return try recovery.accepting(pass, from: selection)
    }
}
