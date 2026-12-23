//
//  VideoFrameReaderError.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

nonisolated enum VideoFrameReaderError: Error, Equatable {
    case invalidTimeRange
    case missingVideoTrack
    case cannotAddOutput
    case cannotStartReading
    case invalidFrame
    case invalidFrameTime
    case noFrames
    case readingFailed
}
