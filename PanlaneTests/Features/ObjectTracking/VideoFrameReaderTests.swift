//
//  VideoFrameReaderTests.swift
//  Panlane
//

import CoreMedia
import Testing

@testable import Panlane

@Suite("Video frame reader")
struct VideoFrameReaderTests {

    // MARK: - Tests

    @Test("Only the frame that was on screen moves to the selected time")
    func visibleFrame() {
        let range = CMTimeRange(start: time(510), end: time(2000))
        let frame = time(40)

        #expect(VideoFrameReader.presentationTime(start: time(480), duration: frame, in: range) == time(510))
        #expect(VideoFrameReader.presentationTime(start: time(510), duration: frame, in: range) == time(510))
        #expect(VideoFrameReader.presentationTime(start: time(520), duration: frame, in: range) == time(520))
        #expect(VideoFrameReader.presentationTime(start: time(440), duration: frame, in: range) == nil)
        #expect(VideoFrameReader.presentationTime(start: time(470), duration: frame, in: range) == nil)
        #expect(VideoFrameReader.presentationTime(start: time(480), duration: .invalid, in: range) == nil)
        #expect(VideoFrameReader.presentationTime(start: time(2000), duration: frame, in: range) == nil)
    }

    // MARK: - Private Methods

    private func time(_ milliseconds: Int64) -> CMTime {
        CMTime(value: milliseconds, timescale: 1000)
    }
}
