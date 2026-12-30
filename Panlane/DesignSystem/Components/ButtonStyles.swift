//
//  ButtonStyles.swift
//  Panlane
//
//  Created by Anton on 12/21/26.
//

import SwiftUI

struct PrimaryButtonStyle: ButtonStyle {

    // MARK: - Private Properties

    @Environment(\.isEnabled) private var isEnabled

    // MARK: - Methods

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.button)
            .foregroundStyle(isEnabled ? Color(.onAccent) : Color(.textSecondary))
            .multilineTextAlignment(.center)
            .padding(.horizontal, Spacing.large)
            .padding(.vertical, Spacing.medium)
            .frame(
                maxWidth: .infinity,
                minHeight: LayoutMetrics.primaryButtonMinHeight
            )
            .background(
                isEnabled ? Color.accentColor : Color(.textSecondary).opacity(0.24),
                in: RoundedRectangle(
                    cornerRadius: LayoutMetrics.primaryButtonCornerRadius,
                    style: .continuous
                )
            )
            .contentShape(Rectangle())
            .modifier(ButtonFeedback(isPressed: configuration.isPressed))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.button)
            .foregroundStyle(Color(.textPrimary))
            .multilineTextAlignment(.center)
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small)
            .frame(
                minWidth: LayoutMetrics.minimumTapTarget,
                minHeight: LayoutMetrics.minimumTapTarget
            )
            .contentShape(Rectangle())
            .modifier(ButtonFeedback(isPressed: configuration.isPressed))
    }
}

private struct ButtonFeedback: ViewModifier {

    // MARK: - Private Properties

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Properties

    let isPressed: Bool

    // MARK: - Methods

    func body(content: Content) -> some View {
        let pressed = isEnabled && isPressed

        content
            .compositingGroup()
            .scaleEffect(pressed && !reduceMotion ? 0.98 : 1)
            .opacity(pressed ? 0.8 : 1)
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.12),
                value: pressed
            )
            .opacity(isEnabled ? 1 : 0.5)
    }
}

// MARK: - Previews

#Preview("Button Styles") {
    @Previewable @State var isDisabled = false

    ScrollView {
        VStack(spacing: Spacing.xxLarge) {
            VStack(spacing: Spacing.small) {
                Button(
                    "Choose video",
                    systemImage: "photo.on.rectangle"
                ) {}
                    .buttonStyle(PrimaryButtonStyle())

                Button(
                    "Try sample video",
                    systemImage: "play.circle"
                ) {}
                    .buttonStyle(SecondaryButtonStyle())
            }
            .disabled(isDisabled)

            Button("Reframe video") {}
                .buttonStyle(PrimaryButtonStyle())
                .disabled(true)

            Toggle("Disable buttons", isOn: $isDisabled)
                .foregroundStyle(Color(.textPrimary))
        }
        .padding(Spacing.xLarge)
    }
    .background(Color(.appBackground))
    .preferredColorScheme(.dark)
}
