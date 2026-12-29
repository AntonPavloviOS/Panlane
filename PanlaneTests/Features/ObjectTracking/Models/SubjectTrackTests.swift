//
//  SubjectTrackTests.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import CoreMedia
import Testing

@testable import Panlane

@Suite("Subject track")
struct SubjectTrackTests {

    // MARK: - Tests

    @Test("Preserves the selection and ordered samples")
    func preservesSelectionAndSamples() throws {
        let selection = try makeSelection()

        let samples = [
            try makeSample(at: .zero),
            try makeSample(at: CMTime(value: 1, timescale: 30)),
            try makeSample(at: CMTime(value: 2, timescale: 30)),
        ]

        let track = try #require(
            SubjectTrack(
                selection: selection,
                samples: samples
            )
        )

        #expect(track.selection == selection)
        #expect(track.samples == samples)
    }

    @Test("Accepts a single tracking sample")
    func acceptsSingleSample() throws {
        let selection = try makeSelection()
        let sample = try makeSample(at: .zero)

        let track = SubjectTrack(
            selection: selection,
            samples: [sample]
        )

        #expect(track != nil)
    }

    @Test("Rejects an empty collection of samples")
    func rejectsEmptySamples() throws {
        let selection = try makeSelection()

        let track = SubjectTrack(
            selection: selection,
            samples: []
        )

        #expect(track == nil)
    }

    @Test("Rejects samples in descending time order")
    func rejectsDescendingFrameTimes() throws {
        let selection = try makeSelection()

        let samples = [
            try makeSample(at: .zero),
            try makeSample(at: CMTime(value: 2, timescale: 30)),
            try makeSample(at: CMTime(value: 1, timescale: 30)),
        ]

        let track = SubjectTrack(
            selection: selection,
            samples: samples
        )

        #expect(track == nil)
    }

    @Test("Rejects duplicate frame times")
    func rejectsDuplicateFrameTimes() throws {
        let selection = try makeSelection()
        let frameTime = CMTime(value: 1, timescale: 30)

        let samples = [
            try makeSample(at: frameTime, confidence: 0.9),
            try makeSample(at: frameTime, confidence: 0.7),
        ]

        let track = SubjectTrack(
            selection: selection,
            samples: samples
        )

        #expect(track == nil)
    }

    @Test("Rejects equivalent frame times with different timescales")
    func rejectsEquivalentFrameTimes() throws {
        let selection = try makeSelection()

        let samples = [
            try makeSample(at: CMTime(value: 1, timescale: 30)),
            try makeSample(at: CMTime(value: 20, timescale: 600)),
        ]

        let track = SubjectTrack(
            selection: selection,
            samples: samples
        )

        #expect(track == nil)
    }

    @Test("Supports samples before and after the selected frame")
    func supportsSamplesAroundSelection() throws {
        let selection = try makeSelection()

        let samples = [
            try makeSample(at: CMTime(value: 1, timescale: 1)),
            try makeSample(at: CMTime(value: 2, timescale: 1)),
            try makeSample(at: CMTime(value: 4, timescale: 1)),
            try makeSample(at: CMTime(value: 5, timescale: 1)),
        ]

        let track = try #require(
            SubjectTrack(
                selection: selection,
                samples: samples
            )
        )

        #expect(track.samples == samples)
        #expect(track.selection == selection)
    }

    // MARK: - Private Methods

    private func makeSelection() throws -> SubjectSelection {
        try #require(
            SubjectSelection(
                normalizedRect: CGRect(
                    x: 0.25,
                    y: 0.25,
                    width: 0.5,
                    height: 0.5
                ),
                frameTime: CMTime(value: 3, timescale: 1)
            )
        )
    }

    private func makeSample(
        at frameTime: CMTime,
        confidence: Float = 0.9
    ) throws -> TrackingSample {
        try #require(
            TrackingSample(
                frameTime: frameTime,
                normalizedRect: CGRect(
                    x: 0.25,
                    y: 0.25,
                    width: 0.5,
                    height: 0.5
                ),
                confidence: confidence
            )
        )
    }
}
