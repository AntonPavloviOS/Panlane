//
//  HomeView.swift
//  Panlane
//
//  Created by Anton on 12/21/26.
//

import SwiftUI

struct HomeView: View {
    var onChooseVideo: (() -> Void)?
    var onTrySampleVideo: (() -> Void)?

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PanlaneLogo()
                        .padding(.horizontal, Spacing.xLarge)

                    Spacer(minLength: 0)

                    HomeHeroView()

                    description
                        .padding(.horizontal, Spacing.xLarge)

                    Spacer(minLength: Spacing.xxLarge)

                    actions
                        .padding(.horizontal, Spacing.xLarge)

                    footer
                        .padding(.horizontal, Spacing.xLarge)
                }
                .padding(.vertical, Spacing.medium)
                .frame(
                    maxWidth: .infinity,
                    minHeight: geometry.size.height,
                    alignment: .topLeading
                )
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color(.appBackground).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var description: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text(.homeTitle)
                .modifier(Typography.DisplayTitle())
                .foregroundStyle(Color(.textPrimary))
                .accessibilityAddTraits(.isHeader)

            Text(.homeSubtitle)
                .font(Typography.body)
                .foregroundStyle(Color(.textSecondary))
        }
    }

    private var footer: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.large) {
                footerLinks
            }

            VStack(spacing: Spacing.xSmall) {
                footerLinks
            }
        }
        .frame(maxWidth: .infinity)
        .font(Typography.caption)
        .foregroundStyle(Color(.textSecondary))
        .tint(Color(.textSecondary))
    }

    @ViewBuilder
    private var footerLinks: some View {
        if let url = AppLinks.privacyPolicy {
            Link(destination: url) {
                Text(.homePrivacyPolicy)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
        }

        if let url = AppLinks.support {
            Link(destination: url) {
                Text(.homeSupport)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
    }

    private var actions: some View {
        VStack(spacing: Spacing.small) {
            Button(
                .homeChooseVideo,
                systemImage: "photo.on.rectangle"
            ) {
                onChooseVideo?()
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(onChooseVideo == nil)

            Button(
                .homeTrySampleVideo,
                systemImage: "play.circle"
            ) {
                onTrySampleVideo?()
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(onTrySampleVideo == nil)
        }
    }
}

#Preview("Home") {
    HomeView(
        onChooseVideo: {},
        onTrySampleVideo: {}
    )
}

#Preview("Home - Accessibility") {
    HomeView(
        onChooseVideo: {},
        onTrySampleVideo: {}
    )
    .dynamicTypeSize(.accessibility5)
}
