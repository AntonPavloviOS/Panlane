//
//  CircularProgressView.swift
//  Panlane
//
//  Created by Anton on 12/30/26.
//

import SwiftUI

struct CircularProgressView: View {

    // MARK: - Properties

    let progress: Double
    let title: LocalizedStringResource

    // MARK: - Body

    var body: some View {
        VStack(spacing: Spacing.medium) {
            ZStack {
                Circle()
                    .strokeBorder(.white.opacity(0.12), lineWidth: 8)

                Circle()
                    .trim(from: 0, to: CGFloat(progress))
                    .stroke(
                        Color.accentColor,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .padding(4)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.1), value: progress)

                Text(progress, format: .percent.precision(.fractionLength(0)))
                    .font(.system(.largeTitle, design: .rounded))
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(16)
            }
            .frame(width: 132, height: 132)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(title))
            .accessibilityValue(
                Text(progress, format: .percent.precision(.fractionLength(0)))
            )

            Text(title)
                .font(.headline)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
    }
}
