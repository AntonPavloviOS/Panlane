//
//  VideoExportServiceTests.swift
//  Panlane
//
//  Created by Anton on 12/26/26.
//

import AudioToolbox
import AVFoundation
import CoreGraphics
import Foundation
import Testing

@testable import Panlane

@Suite("Vertical MP4 export", .serialized, .timeLimit(.minutes(2)))
struct VideoExportServiceTests {

    // MARK: - Tests

    @Test(
        "Renders the moving marker with or without a longer audio track",
        arguments: ["TrackingMarker", "ExportAudioTail"], [VideoExportQuality.hd720, .fullHD]
    )
    func exportMarker(name: String, quality: VideoExportQuality) async throws {
        try await checkExport(name: name, quality: quality, ratio: .nineBySixteen)
    }

    @Test(
        "The 720 px preset follows the marker and trims trailing audio for both wider crops",
        arguments: [ReframingAspectRatio.fourByFive, .square]
    )
    func widerCrops(ratio: ReframingAspectRatio) async throws {
        try await checkExport(name: "ExportAudioTail", quality: .hd720, ratio: ratio)
    }

    @Test(
        "A rotated 4K60 video keeps its timing at native and reduced resolutions",
        arguments: [VideoExportQuality.automatic, .hd720, .fullHD]
    )
    func portrait4K(quality: VideoExportQuality) async throws {
        let video = try await VideoImportService().importSample(
            named: "ExportPortrait4K",
            withExtension: "mp4",
            in: Bundle(for: ExportBundleToken.self)
        )
        let preview = try ExportFixture.preview(for: video)
        let file = try await VideoExportService().export(
            video: video, preview: preview, quality: quality
        )
        defer { withExtendedLifetime(file) {} }
        let asset = AVURLAsset(url: file.url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try #require(tracks.first)
        let (size, transform, rate) = try await track.load(
            .naturalSize, .preferredTransform, .nominalFrameRate
        )
        let displayed = CGRect(origin: .zero, size: size).applying(transform).standardized
        let portrait = CGSize(width: 2160, height: 3840)
        let expected = try #require(quality.renderSize(for: portrait))
        #expect(displayed.size == expected)
        #expect(abs(rate - 60) < 0.1)
        let duration = try await asset.load(.duration)
        #expect(abs(duration.seconds - 2) < 0.02)

        // Auto can reuse the original H.264 stream. Downscaling requires a new encode.
        if quality != .automatic {
            let expectedCodec = await Self.preferredCodec(for: video.url)
            let formats = try await track.load(.formatDescriptions)
            let format = try #require(formats.first)
            let codec = CMFormatDescriptionGetMediaSubType(format)
            #expect(codec == expectedCodec)
        }
    }

    @Test(
        "Auto preserves the moving crop without enlarging a small source",
        arguments: ReframingAspectRatio.allCases
    )
    func smallSource(ratio: ReframingAspectRatio) async throws {
        let video = try await VideoImportService().importSample(
            named: "TrackingMarker",
            withExtension: "mp4",
            in: Bundle(for: ExportBundleToken.self)
        )
        let preview = try ExportFixture.preview(for: video, aspectRatio: ratio)
        let file = try await VideoExportService().export(video: video, preview: preview)
        defer { withExtendedLifetime(file) {} }
        let asset = AVURLAsset(url: file.url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try #require(tracks.first)
        let size = try await track.load(.naturalSize)
        let expected = switch ratio {
        case .nineBySixteen: CGSize(width: 198, height: 352)
        case .fourByFive: CGSize(width: 288, height: 360)
        case .square: CGSize(width: 360, height: 360)
        }
        #expect(size == expected)
        try await Self.checkMarker(in: file.url, ratio: ratio)
    }

    @Test("A recovered MP4 follows the marker across a gap and excludes the audio tail")
    func recoveredExport() async throws {
        let video = try await VideoImportService().importSample(
            named: "ExportAudioTail",
            withExtension: "mp4",
            in: Bundle(for: ExportBundleToken.self)
        )
        let first = try ExportFixture.tracking(first: 0, last: 6)
        let partial = try await ReframingPreview.prepare(tracking: first, video: video)
        let recovery = try #require(
            TrackingRecovery(original: first, videoTrackEnd: partial.videoTrackEnd)
        )
        let second = try ExportFixture.tracking(first: 17, last: 49)
        let joined = try recovery.accepting(second, from: second.track.selection)
        let preview = try await ReframingPreview.prepare(tracking: joined, video: video)
        let file = try await VideoExportService().export(video: video, preview: preview)
        defer { withExtendedLifetime(file) {} }

        let asset = AVURLAsset(url: file.url)
        let duration = try await asset.load(.duration)
        #expect(abs(duration.seconds - 2) < 0.05)
        try await Self.checkMarker(in: file.url)
    }

    @Test("Long exports publish each percentage once and reserve completion for the verified file")
    func progressUpdates() {
        var limiter = ProcessingProgress()
        let invalid: [Double] = [.nan, -.infinity, .infinity, -1, 0]
        let ignored = invalid.compactMap { limiter.update($0) }
        #expect(ignored.isEmpty)
        let updates = (0 ... 6000).compactMap { limiter.update(Double($0) / 6000) }
        #expect(updates == (1 ... 99).map { Double($0) / 100 })
        let stale = [0.5, 0.99, 1, 2].compactMap { limiter.update($0) }
        #expect(stale.isEmpty)
    }

    @Test("A cancelled export stops before opening the source file")
    func cancelledExport() async throws {
        let video = ExportFixture.video()
        let preview = try ExportFixture.preview(for: video)
        let operation = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await VideoExportService().export(video: video, preview: preview)
        }

        await #expect(throws: CancellationError.self) {
            _ = try await operation.value
        }
    }

    @Test("Discarding an export removes only its temporary file")
    func cleanup() async throws {
        let other = try await ExportedVideo()
        defer { withExtendedLifetime(other) {} }
        try Data([1]).write(to: other.url)
        let discarded = try await discardFile()
        #expect(discarded != other.url)
        #expect(!FileManager.default.fileExists(atPath: discarded.path(percentEncoded: false)))
        let directory = discarded.deletingLastPathComponent()
        #expect(!FileManager.default.fileExists(atPath: directory.path(percentEncoded: false)))
        #expect(FileManager.default.fileExists(atPath: other.url.path(percentEncoded: false)))
    }

    // MARK: - Private Methods

    private func checkExport(name: String, quality: VideoExportQuality, ratio: ReframingAspectRatio) async throws {
        let video = try await VideoImportService().importSample(
            named: name,
            withExtension: "mp4",
            in: Bundle(for: ExportBundleToken.self)
        )
        let preview = try ExportFixture.preview(for: video, aspectRatio: ratio)
        let file = try await VideoExportService().export(
            video: video, preview: preview, quality: quality
        )
        defer { withExtendedLifetime(file) {} }

        #expect(file.url != video.url)
        #expect(file.url.pathExtension == "mp4")

        let asset = AVURLAsset(url: file.url)
        let duration = try await asset.load(.duration)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try #require(tracks.first)
        let (size, transform, rate) = try await track.load(
            .naturalSize, .preferredTransform, .nominalFrameRate
        )
        let displayed = CGRect(origin: .zero, size: size).applying(transform).standardized
        let expected = try #require(quality.renderSize(for: video.displaySize, aspectRatio: ratio))
        #expect(displayed.size == expected)
        #expect(abs(duration.seconds - 2) < 0.05)
        #expect(abs(rate - 25) < 0.1)

        let audio = try await asset.loadTracks(withMediaType: .audio)
        if name == "ExportAudioTail" {
            let sound = try #require(audio.first)
            let (range, formats) = try await sound.load(.timeRange, .formatDescriptions)
            let format = try #require(formats.first)
            #expect(CMFormatDescriptionGetMediaSubType(format) == kAudioFormatMPEG4AAC)
            #expect(abs(range.start.seconds) < 0.05)
            #expect(abs(range.duration.seconds - 2) < 0.05)
        } else {
            #expect(audio.isEmpty)
        }

        try await Self.checkMarker(in: file.url, ratio: ratio)
    }

    private func discardFile() async throws -> URL {
        let output = try await ExportedVideo()
        try Data([2]).write(to: output.url)
        return output.url
    }

    @concurrent
    private static func preferredCodec(for url: URL) async -> CMVideoCodecType {
        let asset = AVURLAsset(url: url)
        let preset = AVAssetExportPresetHEVCHighestQuality
        guard await AVAssetExportSession.compatibility(
                  ofExportPreset: preset, with: asset, outputFileType: .mp4
              ), let session = AVAssetExportSession(asset: asset, presetName: preset),
              session.supportedFileTypes.contains(.mp4) else {
            return kCMVideoCodecType_H264
        }
        return kCMVideoCodecType_HEVC
    }

    // A fixed center crop misses the marker near both ends of the clip.
    @concurrent
    private static func checkMarker(in url: URL, ratio: ReframingAspectRatio = .nineBySixteen) async throws {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 180, height: 320)
        generator.requestedTimeToleranceBefore = CMTime(value: 1, timescale: 50)
        generator.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 50)

        // Wider crops reach the source boundary sooner. Sample inside the panning interval.
        let frames = ratio == .nineBySixteen ? [2, 25, 47] : [8, 25, 42]
        for frame in frames {
            let (image, _) = try await generator.image(at: ExportFixture.time(frame))
            let center = try markerCenter(in: image)
            #expect(abs(center - 0.5) < 0.15)
        }
    }

    private nonisolated static func markerCenter(in image: CGImage) throws -> Double {
        let width = 90
        let height = 160
        let context = try #require(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            )
        )
        let size = CGSize(width: CGFloat(width), height: CGFloat(height))
        context.draw(image, in: CGRect(origin: .zero, size: size))
        let data = try #require(context.data)
        let pixels = data.assumingMemoryBound(to: UInt8.self)
        var count = 0
        var total = 0
        for row in 0 ..< height {
            let offset = row * context.bytesPerRow
            for column in 0 ..< width where pixels[offset + column] > 150 {
                total += column
                count += 1
            }
        }
        try #require(count > 100)
        return Double(total) / Double(count * width)
    }
}

private final class ExportBundleToken: NSObject {}
