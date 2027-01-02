//
//  ObjectTrackingScreen.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import AVFoundation
import SwiftUI

struct ObjectTrackingScreen: View {

    // MARK: - Properties

    let playback: VideoPlaybackViewModel
    let tracking: ObjectTrackingViewModel
    let selection: SubjectSelection?
    let onClose: () -> Void

    // MARK: - Body

    var body: some View {
        Group {
            switch tracking.state {
            case .idle:
                EmptyView()

            case .analyzing:
                GeometryReader { geometry in
                    HStack(spacing: 0) {
                        if let videoWidth = geometry.splitLeadingWidth {
                            selectedFrame
                                .frame(width: videoWidth)
                        }

                        analysis
                    }
                }

            case .ready(let timeline):
                preview(timeline)

            case .failed(let error):
                failure(error)
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if case .ready = tracking.state {
                    Button(.commonEdit, action: onClose)
                } else if !tracking.isAnalyzing {
                    Button(.commonCancel, action: onClose)
                }
            }
        }
    }

    // MARK: - Analysis

    private var selectedFrame: some View {
        VideoPlaybackContent(model: playback) { mapper in
            if let selection,
               let frame = mapper.displayRect(from: selection.normalizedRect) {
                Rectangle()
                    .strokeBorder(Color.accentColor, lineWidth: 2)
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
            }
        }
        .disabled(true)
        .accessibilityHidden(true)
    }

    private var analysis: some View {
        VStack(spacing: Spacing.medium) {
            Spacer(minLength: 0)
            CircularProgressView(progress: tracking.progress, title: .objectTrackingAnalyzing)
            Text(.objectTrackingOnDevice)
                .font(.subheadline)
                .foregroundStyle(Color(.textSecondary))
            Spacer(minLength: 0)
            Button(action: onClose) {
                Text(.commonCancel)
                    .frame(maxWidth: .infinity, minHeight: LayoutMetrics.minimumTapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color(.textSecondary))
            .padding(.bottom, Spacing.xxLarge)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Spacing.xLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Tracking Preview

    private func preview(
        _ timeline: TrackingTimeline
    ) -> some View {
        VStack(spacing: Spacing.small) {
            ReframingPreviewContent(model: playback, tracking: timeline)

            if timeline.endReason == .subjectLost {
                let time = Duration.seconds(
                    timeline.end.seconds
                ).formatted(
                    .time(
                        pattern: .minuteSecond(
                            padMinuteToLength: 2,
                            fractionalSecondsLength: 2
                        )
                    )
                )

                let label = Text(.objectTrackingEndLabel)

                let value = Text(verbatim: time)
                    .monospacedDigit()

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.small) {
                        label
                        value
                    }
                    .fixedSize()

                    VStack(spacing: 0) {
                        label
                        value
                    }
                }
                .font(Typography.caption)
                .foregroundStyle(Color(.textSecondary))
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .combine)
                .padding(.horizontal, Spacing.xLarge)
                .padding(.bottom, Spacing.small)
            }
        }
    }

    // MARK: - Error Handling

    private func failure(
        _ error: any Error
    ) -> some View {
        let message: LocalizedStringResource
        let canRetry: Bool

        switch error as? ObjectTrackingError {
        case .subjectLost, .noObservations, .invalidSelectionTime:
            message = .objectTrackingSelectionHint
            canRetry = false

        case .unsupportedOrientation:
            message = .objectTrackingUnsupported
            canRetry = false

        default:
            message = MediaFailure(error, leftForeground: tracking.leftForeground)?.message
                ?? .objectTrackingErrorMessage
            canRetry = true
        }

        return ContentUnavailableView {
            Label(
                .objectTrackingErrorTitle,
                systemImage: "viewfinder"
            )
        } description: {
            Text(message)
        } actions: {
            if canRetry,
               let selection,
               playback.state == .paused {
                Button(.commonRetry) {
                    tracking.startTracking(
                        in: playback.video,
                        from: selection
                    )
                }
                .buttonStyle(.bordered)
            }
        }
    }
}
