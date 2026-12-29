//
//  ObjectTrackingScreen.swift.swift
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

    // MARK: - Body

    var body: some View {
        Group {
            switch tracking.state {
            case .idle:
                EmptyView()

            case .analyzing:
                ProgressView {
                    Text(.objectTrackingAnalyzing)
                }
                .controlSize(.large)
                .tint(Color.accentColor)
                .multilineTextAlignment(.center)
                .padding()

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
                    Button(.commonDone, action: close)
                } else {
                    Button(.commonCancel, action: close)
                }
            }
        }
    }

    // MARK: - Actions

    private func close() {
        playback.pause()
        tracking.reset()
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
                .font(.footnote)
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
            message = .objectTrackingErrorMessage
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
