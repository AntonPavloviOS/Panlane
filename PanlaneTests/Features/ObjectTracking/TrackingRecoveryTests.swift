//
//  TrackingRecoveryTests.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import CoreMedia
import Testing

@testable import Panlane

@Suite("Tracking recovery boundaries")
struct TrackingRecoveryTests {

    // MARK: - Nested Types

    private typealias Fixture = RecoveryFixture

    // MARK: - Tests

    @Test("Only the missing portion of a video can be selected")
    func eligibleFrames() throws {
        let partial = try Fixture.pass(from: 200, until: 1400, center: 0.25)
        let recovery = try #require(TrackingRecovery(original: partial, videoTrackEnd: Fixture.videoEnd))

        #expect(!recovery.allows(.invalid))
        #expect(!recovery.allows(.indefinite))
        #expect(!recovery.allows(Fixture.time(1399)))
        #expect(recovery.allows(partial.end))
        #expect(recovery.allows(Fixture.time(7999)))
        #expect(!recovery.allows(Fixture.videoEnd))
        #expect(!recovery.allows(Fixture.time(8500)))
        #expect(TrackingRecovery(original: partial, videoTrackEnd: partial.end) == nil)
        #expect(TrackingRecovery(original: partial, videoTrackEnd: .invalid) == nil)
    }

    @Test("Recovered boxes follow the correct segment after backward seeks")
    func multipleRecoveries() throws {
        let first = try Fixture.pass(from: 200, until: 1400, center: 0.2)
        let second = try Fixture.pass(from: 2700, until: 4200, center: 0.8)
        let third = try Fixture.pass(from: 6000, until: 8000, center: 0.4, reason: .videoEnd)
        let partial = try first.appending(second)
        let result = try partial.appending(third)

        #expect(result.segments.count == 3)
        #expect(result.start == first.start)
        #expect(result.end == Fixture.videoEnd)
        #expect(result.endReason == .videoEnd)
        #expect(result.rect(at: third.start) == third.track.selection.normalizedRect)
        #expect(result.rect(at: Fixture.time(5999)) == nil)
        #expect(result.rect(at: second.end) == nil)
        #expect(result.rect(at: second.start) == second.track.selection.normalizedRect)
        #expect(result.rect(at: Fixture.time(2699)) == nil)
        #expect(result.rect(at: first.end) == nil)
        #expect(result.rect(at: Fixture.time(1399)) == first.track.selection.normalizedRect)
        #expect(result.rect(at: Fixture.time(199)) == nil)
        #expect(result.rect(at: result.end) == nil)
        #expect(first.segments.count == 1)
        #expect(partial.endReason == .subjectLost)
        #expect(TrackingRecovery(original: result, videoTrackEnd: Fixture.videoEnd) == nil)
    }

    @Test("Adjacent segments meet exactly at their exclusive cutoff")
    func adjacentSegments() throws {
        let first = try Fixture.pass(from: 0, until: 800, center: 0.25)
        let second = try Fixture.pass(from: 800, until: 2000, center: 0.75)
        let result = try first.appending(second)
        #expect(result.rect(at: Fixture.time(799)) == first.track.selection.normalizedRect)
        #expect(result.rect(at: Fixture.time(800)) == second.track.selection.normalizedRect)
        #expect(result.rect(at: Fixture.time(839)) == second.track.selection.normalizedRect)
    }

    @Test("Rejects overlaps, invalid observations, repeated merges and completed tracks")
    func invalidPasses() throws {
        let first = try Fixture.pass(from: 0, until: 1000, center: 0.2)
        let overlap = try Fixture.pass(from: 999, until: 2000, center: 0.5)
        let next = try Fixture.pass(from: 2000, until: 3000, center: 0.5)
        let complete = try Fixture.pass(from: 3000, until: 8000, center: 0.6, reason: .videoEnd)
        let badEnd = TrackingTimeline(track: next.track, end: Fixture.time(2040))
        let combined = try next.appending(complete)

        for invalid in [overlap, badEnd, combined] {
            #expect(throws: ObjectTrackingError.invalidTimeline) {
                try first.appending(invalid)
            }
        }
        let closed = TrackingTimeline(track: first.track, end: first.end)
        #expect(throws: ObjectTrackingError.invalidTimeline) {
            try closed.appending(next)
        }
    }

    @Test("Only the requested pass can replace a partial result")
    func invalidServiceResponses() throws {
        let first = try Fixture.pass(from: 0, until: 1000, center: 0.2)
        let recovery = try #require(TrackingRecovery(original: first, videoTrackEnd: Fixture.videoEnd))
        let selected = try Fixture.selection(2000, center: 0.7)
        let wrongSubject = try Fixture.pass(from: 2000, until: 4000, center: 0.6)
        let tooLong = try Fixture.pass(from: 2000, until: 8100, center: 0.7)
        let tooShort = try Fixture.pass(from: 2000, until: 7000, center: 0.7, reason: .videoEnd)
        for invalid in [wrongSubject, tooLong, tooShort] {
            #expect(throws: ObjectTrackingError.invalidTimeline) {
                try recovery.accepting(invalid, from: selected)
            }
        }
        #expect(recovery.original == first)
    }
}
