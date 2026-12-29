//
//  CropFrameView.swift
//  Panlane
//
//  Created by Anton on 12/21/26.
//

import SwiftUI

struct CropFrameView: View {

    // MARK: - Private Properties

    private let cornerLineWidth: CGFloat = 4

    // MARK: - Body

    var body: some View {
        Rectangle()
            .strokeBorder(
                Color(.textPrimary).opacity(0.3),
                lineWidth: 1
            )
            .overlay {
                CropCorners()
                    .stroke(
                        Color.accentColor,
                        style: StrokeStyle(
                            lineWidth: cornerLineWidth,
                            lineCap: .butt,
                            lineJoin: .miter
                        )
                    )
                    .padding(cornerLineWidth / 2)
            }
            .aspectRatio(9.0 / 16.0, contentMode: .fit)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private nonisolated struct CropCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let length = min(rect.width, rect.height) * 0.15

        let horizontal = [
            (rect.minX, length),
            (rect.maxX, -length),
        ]

        let vertical = [
            (rect.minY, length),
            (rect.maxY, -length),
        ]

        var path = Path()

        for (x, dx) in horizontal {
            for (y, dy) in vertical {
                path.addLines([
                    CGPoint(x: x + dx, y: y),
                    CGPoint(x: x, y: y),
                    CGPoint(x: x, y: y + dy),
                ])
            }
        }

        return path
    }
}

// MARK: - Previews

#Preview("Crop Frame") {
    Image(.homeHero)
        .resizable()
        .scaledToFit()
        .overlay {
            CropFrameView()
                .padding(.vertical, Spacing.xxxLarge)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.appBackground))
        .preferredColorScheme(.dark)
}
