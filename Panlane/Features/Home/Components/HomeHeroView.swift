//
//  HomeHeroView.swift
//  Panlane
//
//  Created by Anton on 12/21/26.
//

import SwiftUI

struct HomeHeroView: View {

    // MARK: - Private Properties

    private let backgroundColor = Color(.appBackground)

    // MARK: - Body

    var body: some View {
        Image(.homeHero)
            .resizable()
            .scaledToFit()
            .overlay {
                edgeGradient
            }
            .overlay {
                framingOverlay
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: - Private Views

    private var edgeGradient: some View {
        LinearGradient(
            stops: [
                .init(color: backgroundColor, location: 0),
                .init(color: backgroundColor.opacity(0), location: 0.18),
                .init(color: backgroundColor.opacity(0), location: 0.72),
                .init(color: backgroundColor, location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var framingOverlay: some View {
        ZStack {
            backgroundColor.opacity(0.45)

            CropFrameView()
                .background {
                    Color.black
                        .blendMode(.destinationOut)
                }
                .padding(.vertical, Spacing.xxxLarge)
        }
        .compositingGroup()
    }
}

// MARK: - Previews

#Preview("Home Hero") {
    HomeHeroView()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.appBackground))
        .preferredColorScheme(.dark)
}
