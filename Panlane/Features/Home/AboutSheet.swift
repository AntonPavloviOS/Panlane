//
//  AboutSheet.swift
//  Panlane
//
//  Created by Anton on 12/29/26.
//

import Foundation
import SwiftUI

struct AboutSheet: View {

    // MARK: - Private Properties

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var sheetHeight: CGFloat = 352

    // MARK: - Computed Properties

    private var version: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.large) {
                heading
                links
                Text(.aboutDeveloper)
                    .font(Typography.caption)
                    .foregroundStyle(Color(.textSecondary))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Spacing.xLarge)
            .padding(.vertical, Spacing.xxLarge)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(.commonDone) { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, Spacing.xLarge)
                .padding(.vertical, Spacing.small)
                .background(Color(.appBackground))
        }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(sheetHeight), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(.appBackground))
    }

    // MARK: - Private Views

    private var heading: some View {
        VStack(spacing: Spacing.small) {
            PanlaneLogo()
                .accessibilityAddTraits(.isHeader)

            if let version {
                Text("Version \(version)")
                    .font(.caption)
                    .foregroundStyle(Color(.textSecondary))
            }

            Text(.aboutDescription)
                .font(.subheadline)
                .foregroundStyle(Color(.textSecondary))
                .multilineTextAlignment(.center)
        }
    }

    private var links: some View {
        VStack(spacing: 0) {
            link(.homePrivacyPolicy, icon: "hand.raised", to: .privacyPolicy)
            Divider()
            link(.homeSupport, icon: "envelope", to: .support)
        }
        .padding(.horizontal, Spacing.medium)
        .background(Color(.surface), in: RoundedRectangle(cornerRadius: LayoutMetrics.panelCornerRadius))
    }

    // MARK: - Private Methods

    private func link(_ title: LocalizedStringResource, icon: String, to page: AppLink) -> some View {
        Link(destination: page.url) {
            HStack(spacing: Spacing.medium) {
                Image(systemName: icon)
                    .foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                Text(title)
                    .foregroundStyle(Color(.textPrimary))
                Spacer(minLength: Spacing.small)
                Image(systemName: "arrow.up.right")
                    .font(.caption)
                    .foregroundStyle(Color(.textSecondary))
                    .accessibilityHidden(true)
            }
            .font(.subheadline)
            .padding(.vertical, Spacing.small)
            .frame(minHeight: LayoutMetrics.minimumTapTarget)
            .contentShape(Rectangle())
        }
    }
}
