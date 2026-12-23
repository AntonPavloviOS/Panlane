//
//  SubjectSelectionInstructions.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import Foundation
import SwiftUI

struct SubjectSelectionInstructions: View {
    let hasSelection: Bool
    let isAtEnd: Bool

    var body: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: Spacing.small) {
                illustration
                title
                message
            }

            VStack(spacing: Spacing.small) {
                title
                message
            }

            message

            ScrollView {
                message
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Spacing.xLarge)
        .frame(maxWidth: .infinity)
        .containerRelativeFrame(.vertical) { height, _ in
            min(height * 0.25, 176)
        }
    }

    // MARK: - Illustration

    private var illustration: some View {
        RoundedRectangle(cornerRadius: 4)
            .stroke(
                style: StrokeStyle(
                    lineWidth: 2,
                    dash: [6, 4]
                )
            )
            .frame(width: 64, height: 36)
            .overlay {
                Image(systemName: illustrationName)
                    .font(.system(size: 20, weight: .medium))
            }
            .foregroundStyle(Color.accentColor)
            .accessibilityHidden(true)
    }

    private var illustrationName: String {
        if isAtEnd {
            return "arrow.counterclockwise"
        }

        return hasSelection ? "arrow.right" : "hand.tap"
    }

    // MARK: - Content

    private var title: some View {
        Text(titleResource)
            .font(.title2.bold())
            .foregroundStyle(Color(.textPrimary))
            .accessibilityAddTraits(.isHeader)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var message: some View {
        Text(messageResource)
            .font(Typography.body)
            .foregroundStyle(Color(.textSecondary))
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Localization

    private var titleResource: LocalizedStringResource {
        hasSelection
            ? .subjectSelectionAdjustTitle
            : .subjectSelectionChooseTitle
    }

    private var messageResource: LocalizedStringResource {
        if isAtEnd {
            return .subjectSelectionEndedMessage
        }

        return hasSelection
            ? .subjectSelectionAdjustMessage
            : .subjectSelectionChooseMessage
    }
}

// MARK: - Previews

#Preview("Select subject") {
    SubjectSelectionInstructions(
        hasSelection: false,
        isAtEnd: false
    )
    .preferredColorScheme(.dark)
}

#Preview("Adjust selection") {
    SubjectSelectionInstructions(
        hasSelection: true,
        isAtEnd: false
    )
    .preferredColorScheme(.dark)
}

#Preview("Accessibility") {
    SubjectSelectionInstructions(
        hasSelection: true,
        isAtEnd: false
    )
    .environment(\.dynamicTypeSize, .accessibility5)
    .preferredColorScheme(.dark)
}
