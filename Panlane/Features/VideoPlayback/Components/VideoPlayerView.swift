//
//  VideoPlayerView.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import AVFoundation
import SwiftUI
import UIKit

struct VideoPlayerView: UIViewRepresentable {
    let player: AVPlayer
    let onVideoRectChange: @MainActor (CGRect) -> Void

    // MARK: - UIViewRepresentable

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()

        view.playerLayer.videoGravity = .resizeAspect
        view.playerLayer.player = player
        view.onVideoRectChange = onVideoRectChange

        view.startObserving()

        return view
    }

    func updateUIView(
        _ uiView: PlayerView,
        context: Context
    ) {
        uiView.onVideoRectChange = onVideoRectChange

        guard uiView.playerLayer.player !== player else {
            return
        }

        uiView.playerLayer.player = player
    }

    static func dismantleUIView(
        _ uiView: PlayerView,
        coordinator: Void
    ) {
        uiView.stopObserving()
        uiView.playerLayer.player = nil
    }

    // MARK: - Player View

    final class PlayerView: UIView {

        override static var layerClass: AnyClass {
            AVPlayerLayer.self
        }

        var playerLayer: AVPlayerLayer {
            // The layer type is guaranteed by the layerClass override.
            // swiftlint:disable:next force_cast
            layer as! AVPlayerLayer
        }

        var onVideoRectChange: (@MainActor (CGRect) -> Void)?

        private var observations: [NSKeyValueObservation] = []
        private var lastVideoRect: CGRect?

        // MARK: - Observation

        func startObserving() {
            observations = [
                playerLayer.observe(
                    \.videoRect,
                    options: [.initial, .new]
                ) { @Sendable [weak self] _, _ in
                    self?.scheduleVideoRectUpdate()
                },

                playerLayer.observe(
                    \.isReadyForDisplay,
                    options: [.new]
                ) { @Sendable [weak self] _, _ in
                    self?.scheduleVideoRectUpdate()
                },
            ]
        }

        func stopObserving() {
            observations.forEach { $0.invalidate() }
            observations.removeAll()

            onVideoRectChange = nil
            lastVideoRect = nil
        }

        // MARK: - Video Geometry

        nonisolated private func scheduleVideoRectUpdate() {
            Task { @MainActor [weak self] in
                self?.publishVideoRect()
            }
        }

        private func publishVideoRect() {
            guard let onVideoRectChange else {
                return
            }

            let rect = playerLayer.isReadyForDisplay
                ? playerLayer.videoRect
                : CGRect.zero

            guard rect != lastVideoRect else {
                return
            }

            lastVideoRect = rect

            onVideoRectChange(rect)
        }
    }
}
