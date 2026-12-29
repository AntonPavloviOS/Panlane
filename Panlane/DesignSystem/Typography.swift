//
//  Typography.swift
//  Panlane
//
//  Created by Anton on 12/21/26.
//

import SwiftUI

enum Typography {

    // MARK: - Nested Types

    struct DisplayTitle: ViewModifier {

        // MARK: - Private Properties

        @ScaledMetric(relativeTo: .largeTitle)
        private var size: CGFloat = 40

        // MARK: - Methods

        func body(content: Content) -> some View {
            content
                .font(.system(size: size, weight: .bold))
        }
    }

    // MARK: - Static Properties

    static let hero: Font = .largeTitle.bold()
    static let screenTitle: Font = .title3.weight(.semibold)
    static let sectionTitle: Font = .title2.bold()
    static let body: Font = .body
    static let button: Font = .headline
    static let caption: Font = .footnote
    static let timecode: Font = .footnote.monospacedDigit()
}

// MARK: - Previews

#Preview("Typography") {
    ScrollView {
        VStack(alignment: .leading, spacing: Spacing.xxLarge) {
            Text("Keep motion in frame.")
                .font(Typography.hero)

            Text("Select subject")
                .font(Typography.screenTitle)

            Text("Adjust the box")
                .font(Typography.sectionTitle)

            Text("Turn wide videos into vertical clips.")
                .font(Typography.body)
                .foregroundStyle(Color(.textSecondary))

            Text("Choose video")
                .font(Typography.button)
                .foregroundStyle(Color.accentColor)

            Text("Processed on this iPhone")
                .font(Typography.caption)
                .foregroundStyle(Color(.textSecondary))

            Text("00:04 / 00:12")
                .font(Typography.timecode)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.xLarge)
    }
    .foregroundStyle(Color(.textPrimary))
    .background(Color(.appBackground))
    .preferredColorScheme(.dark)
}
