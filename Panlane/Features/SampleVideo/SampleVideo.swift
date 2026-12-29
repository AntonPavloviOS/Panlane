//
//  SampleVideo.swift
//  Panlane
//
//  Created by Anton on 12/27/26.
//

import CoreGraphics
import CoreMedia
import Foundation

nonisolated struct SampleVideo: Sendable {

    // MARK: - Properties

    let video: ImportedVideo
    let tracking: TrackingTimeline

    // MARK: - Methods

    @concurrent
    static func load(in bundle: Bundle = .main) async throws -> Self {
        try Task.checkCancellation()
        let name = "PanlaneDrive"
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw VideoImportError.sampleVideoNotFound
        }

        let video = try await VideoImportService().importSample(
            named: name,
            withExtension: "mp4",
            in: bundle
        )
        try Task.checkCancellation()

        let data = try Data(contentsOf: url)
        let track = try JSONDecoder().decode(SampleVideoTrack.self, from: data)
        return Self(video: video, tracking: try track.timeline(for: video))
    }
}

/// The renderer supplies the car's bounds in pixels for each frame.
/// Panlane still computes the actual crop and camera motion at playback time.
nonisolated struct SampleVideoTrack: Decodable, Sendable {

    // MARK: - Nested Types

    struct Box: Decodable, Sendable {
        let x: CGFloat
        let y: CGFloat
        let width: CGFloat
        let height: CGFloat
    }

    // MARK: - Properties

    let width: CGFloat
    let height: CGFloat
    let frameRate: Int32
    let frames: [Box]

    // MARK: - Methods

    func timeline(for video: ImportedVideo) throws -> TrackingTimeline {
        guard case .sample = video.source,
              width > 0, height > 0,
              video.displaySize == CGSize(width: width, height: height),
              frameRate > 0, abs(video.nominalFrameRate - Float(frameRate)) < 0.01,
              !frames.isEmpty,
              CMTime(value: Int64(frames.count), timescale: frameRate) == video.duration else {
            throw ObjectTrackingError.invalidTimeline
        }

        let samples = try frames.enumerated().map { index, box in
            let rect = CGRect(
                x: box.x / width,
                y: box.y / height,
                width: box.width / width,
                height: box.height / height
            )
            guard let sample = TrackingSample(
                frameTime: CMTime(value: Int64(index), timescale: frameRate),
                normalizedRect: rect,
                confidence: 1
            ) else {
                throw ObjectTrackingError.invalidTimeline
            }
            return sample
        }

        guard let first = samples.first,
              let selection = SubjectSelection(
                  normalizedRect: first.normalizedRect,
                  frameTime: first.frameTime
              ),
              let track = SubjectTrack(selection: selection, samples: samples) else {
            throw ObjectTrackingError.invalidTimeline
        }
        return TrackingTimeline(track: track, end: video.duration)
    }
}
