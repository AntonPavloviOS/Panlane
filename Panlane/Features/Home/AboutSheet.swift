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
                    .font(.footnote)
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
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.fraction(0.42), .large])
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
            if let url = AppLinks.privacyPolicy {
                link(.homePrivacyPolicy, icon: "hand.raised", url: url)
            }
            if AppLinks.privacyPolicy != nil, AppLinks.support != nil {
                Divider()
            }
            if let url = AppLinks.support {
                link(.homeSupport, icon: "envelope", url: url)
            }
        }
        .padding(.horizontal, Spacing.medium)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Private Methods

    private func link(_ title: LocalizedStringResource, icon: String, url: URL) -> some View {
        Link(destination: url) {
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
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
    }
}
