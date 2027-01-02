//
//  HomeHeroView.swift
//  Panlane
//
//  Created by Anton on 12/21/26.
//

import SwiftUI

struct HomeHeroView: View {

    // MARK: - Properties

    var fadedEdges: Edge.Set = []

    // MARK: - Private Properties

    private let backgroundColor = Color(.appBackground)

    // MARK: - Body

    var body: some View {
        Color.clear
            .overlay {
                Image(.homeHero)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .overlay {
                edgeGradient
            }
            .overlay {
                framingOverlay
            }
            .overlay {
                sideGradient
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

    private var sideGradient: some View {
        LinearGradient(
            stops: [
                .init(color: fade(.leading), location: 0),
                .init(color: backgroundColor.opacity(0), location: 0.18),
                .init(color: backgroundColor.opacity(0), location: 0.82),
                .init(color: fade(.trailing), location: 1),
            ],
            startPoint: .leading,
            endPoint: .trailing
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

    // MARK: - Private Methods

    private func fade(_ edge: Edge.Set) -> Color {
        backgroundColor.opacity(fadedEdges.contains(edge) ? 1 : 0)
    }
}

// MARK: - Previews

#Preview("Home Hero") {
    HomeHeroView()
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.appBackground))
        .preferredColorScheme(.dark)
}
