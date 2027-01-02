//
//  HomeView.swift
//  Panlane
//
//  Created by Anton on 12/21/26.
//

import SwiftUI

struct HomeView: View {

    // MARK: - Static Properties

    private nonisolated static let minimumHeroHeight: CGFloat = 200
    private nonisolated static let textAndActionsHeight: CGFloat = 330

    // MARK: - Properties

    var onChooseVideo: (() -> Void)?
    var onTrySampleVideo: (() -> Void)?

    // MARK: - Private Properties

    @State private var isAboutPresented = false

    // MARK: - Body

    var body: some View {
        GeometryReader { geometry in
            if let leadingWidth = geometry.splitLeadingWidth {
                HStack(spacing: 0) {
                    HomeHeroView(fadedEdges: .trailing)
                        .frame(width: leadingWidth)

                    content(in: geometry, showsHero: false)
                }
            } else {
                content(in: geometry, showsHero: true)
            }
        }
        .background(Color(.appBackground).ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isAboutPresented) {
            AboutSheet()
        }
    }

    // MARK: - Private Views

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

    private var header: some View {
        HStack(spacing: Spacing.small) {
            PanlaneLogo()
                .layoutPriority(1)

            Spacer(minLength: 0)

            Button {
                isAboutPresented = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.title2)
                    .foregroundStyle(Color(.textSecondary))
                    .frame(
                        minWidth: LayoutMetrics.minimumTapTarget,
                        minHeight: LayoutMetrics.minimumTapTarget
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(.homeAbout))
            .accessibilityIdentifier("home.about")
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

    // MARK: - Methods

    nonisolated static func heroHeight(in size: CGSize) -> CGFloat {
        min(size.width, max(minimumHeroHeight, size.height - textAndActionsHeight))
    }

    // MARK: - Private Methods

    private func content(
        in geometry: GeometryProxy,
        showsHero: Bool
    ) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, Spacing.xLarge)

                Spacer(minLength: 0)

                if showsHero {
                    HomeHeroView(fadedEdges: geometry.insetSides)
                        .frame(height: Self.heroHeight(in: geometry.size))
                }

                description
                    .padding(.horizontal, Spacing.xLarge)

                Spacer(minLength: Spacing.xxLarge)

                actions
                    .padding(.horizontal, Spacing.xLarge)

                Spacer(minLength: Spacing.large)
            }
            .padding(.top, Spacing.medium)
            .padding(.bottom, Spacing.xSmall)
            .frame(
                maxWidth: .infinity,
                minHeight: geometry.size.height,
                alignment: .topLeading
            )
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

// MARK: - Previews

#Preview("Home") {
    HomeView(
        onChooseVideo: {},
        onTrySampleVideo: {}
    )
}

#Preview("Home - Wide", traits: .fixedLayout(width: 951, height: 669)) {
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
