//
//  PanlaneLogo.swift
//  Panlane
//
//  Created by Anton on 12/21/26.
//

import SwiftUI

struct PanlaneLogo: View {

    // MARK: - Private Properties

    @ScaledMetric(relativeTo: .largeTitle)
    private var markSize: CGFloat = 44

    // MARK: - Body

    var body: some View {
        HStack(spacing: Spacing.medium) {
            PanlaneMark()
                .fill(Color.accentColor)
                .frame(width: markSize, height: markSize)
                .accessibilityHidden(true)

            Text(verbatim: "Panlane")
                .font(Typography.hero)
                .foregroundStyle(Color(.textPrimary))
        }
    }
}

private nonisolated struct PanlaneMark: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 24

        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(
                x: rect.midX + (x - 12) * unit,
                y: rect.midY + (y - 12) * unit
            )
        }

        var path = Path()

        // Top-left corner
        path.addLines([
            point(8, 2),
            point(1, 2),
            point(1, 9),
        ])

        // Top-right corner
        path.addLines([
            point(16, 2),
            point(23, 2),
            point(23, 9),
        ])

        // Bottom-right corner
        path.addLines([
            point(23, 15),
            point(23, 22),
            point(16, 22),
        ])

        // Road markings
        path.addLines([
            point(4, 22),
            point(7, 17.5),
        ])

        path.addLines([
            point(9, 14.5),
            point(14, 7),
        ])

        return path.strokedPath(
            StrokeStyle(
                lineWidth: 2 * unit,
                lineCap: .butt,
                lineJoin: .round
            )
        )
    }
}

// MARK: - Previews

#Preview("Panlane Logo") {
    VStack(spacing: Spacing.xxxLarge) {
        PanlaneLogo()

        PanlaneMark()
            .fill(Color.accentColor)
            .frame(width: 120, height: 120)

        PanlaneMark()
            .fill(Color(.textPrimary))
            .frame(width: 48, height: 48)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(.appBackground))
    .preferredColorScheme(.dark)
}
