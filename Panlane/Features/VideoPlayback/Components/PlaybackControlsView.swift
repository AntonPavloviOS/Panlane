//
//  PlaybackControlsView.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import Foundation
import SwiftUI

struct PlaybackControlsView: View {

    // MARK: - Static Properties

    private static let minimumTimelineWidth: CGFloat = 112

    // MARK: - Properties

    let model: VideoPlaybackViewModel

    // MARK: - Body

    var body: some View {
        ViewThatFits(in: .horizontal) {
            horizontalControls
            verticalControls
        }
        .padding(.horizontal, Spacing.xLarge)
        .padding(.bottom, Spacing.small)
    }

    // MARK: - Layout

    private var horizontalControls: some View {
        HStack(spacing: Spacing.small) {
            playbackButton

            timeline
                .frame(minWidth: Self.minimumTimelineWidth)

            timeLabel
                .fixedSize()
        }
    }

    private var verticalControls: some View {
        VStack(spacing: Spacing.small) {
            HStack(spacing: Spacing.small) {
                playbackButton
                timeline
            }

            timeLabel
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Playback Button

    private var playbackButton: some View {
        Button(action: model.togglePlayback) {
            playbackButtonLabel
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color(.textPrimary))
                .frame(
                    minWidth: LayoutMetrics.minimumTapTarget,
                    minHeight: LayoutMetrics.minimumTapTarget
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!model.canTogglePlayback)
    }

    @ViewBuilder
    private var playbackButtonLabel: some View {
        if model.state == .ended {
            Label(
                .videoPlaybackReplay,
                systemImage: "arrow.counterclockwise"
            )
        } else if model.showsPause {
            Label(
                .videoPlaybackPause,
                systemImage: "pause.fill"
            )
        } else {
            Label(
                .videoPlaybackPlay,
                systemImage: "play.fill"
            )
        }
    }

    // MARK: - Timeline

    private var timeline: some View {
        Slider(
            value: playbackPosition,
            in: 0 ... model.duration
        ) { isEditing in
            if isEditing {
                model.beginScrubbing()
            } else {
                model.endScrubbing()
            }
        }
        .tint(Color.accentColor)
        .disabled(!model.canScrub)
        .accessibilityLabel(Text(.videoPlaybackPosition))
        .accessibilityValue(Text(verbatim: formattedTime))
        .accessibilityAdjustableAction { direction in
            adjustPlaybackPosition(direction)
        }
    }

    // MARK: - Computed Properties

    private var playbackPosition: Binding<Double> {
        Binding(
            get: { model.currentTime },
            set: { model.updateScrubbing(to: $0) }
        )
    }

    // MARK: - Timecode

    private var timeLabel: some View {
        Text(verbatim: formattedTime)
            .font(Typography.timecode)
            .foregroundStyle(Color(.textSecondary))
            .accessibilityHidden(true)
    }

    // MARK: - Computed Properties

    private var formattedTime: String {
        let total = model.duration.rounded(.up)

        let current = model.currentTime >= model.duration
            ? total
            : model.currentTime.rounded(.down)

        let pattern: Duration.TimeFormatStyle.Pattern =
            total >= 3600
                ? .hourMinuteSecond
                : .minuteSecond(padMinuteToLength: 2)

        let elapsed = Duration.seconds(current)
            .formatted(.time(pattern: pattern))

        let duration = Duration.seconds(total)
            .formatted(.time(pattern: pattern))

        return "\(elapsed) / \(duration)"
    }

    // MARK: - Accessibility

    private func adjustPlaybackPosition(
        _ direction: AccessibilityAdjustmentDirection
    ) {
        guard model.canTogglePlayback else { return }

        let target: Double

        switch direction {
        case .increment:
            target = model.currentTime + 1

        case .decrement:
            target = model.currentTime - 1

        @unknown default:
            return
        }

        model.beginScrubbing()
        model.updateScrubbing(to: target)
        model.endScrubbing()
    }
}
