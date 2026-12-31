//
//  SubjectSelectionInstructions.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import Foundation
import SwiftUI

struct SubjectSelectionInstructions: View {

    // MARK: - Properties

    let hasSelection: Bool
    let isAtEnd: Bool
    let centersInstructions: Bool

    // MARK: - Computed Properties

    private var illustrationName: String {
        if isAtEnd {
            return "arrow.counterclockwise"
        }

        return hasSelection ? "arrow.right" : "hand.tap"
    }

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

    private var compactMessageResource: LocalizedStringResource {
        if isAtEnd {
            return .subjectSelectionEndedCompactMessage
        }

        return hasSelection
            ? .subjectSelectionAdjustCompactMessage
            : .subjectSelectionChooseCompactMessage
    }

    // MARK: - Body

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

            compactMessage

            ScrollView {
                message
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Spacing.xLarge)
        .frame(maxWidth: .infinity)
        .containerRelativeFrame(.vertical, alignment: centersInstructions ? .center : .top) { height, _ in
            min(height * 0.30, 208)
        }
        .padding(.bottom, Spacing.large)
    }

    // MARK: - Private Views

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

    private var title: some View {
        Text(titleResource)
            .font(Typography.sectionTitle)
            .foregroundStyle(Color(.textPrimary))
            .accessibilityAddTraits(.isHeader)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var message: some View {
        instructionText(messageResource)
    }

    private var compactMessage: some View {
        instructionText(compactMessageResource)
            .accessibilityLabel(Text(messageResource))
    }

    // MARK: - Private Methods

    private func instructionText(
        _ resource: LocalizedStringResource
    ) -> some View {
        Text(resource)
            .font(Typography.body)
            .foregroundStyle(Color(.textSecondary))
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Previews

#Preview("Select subject") {
    SubjectSelectionInstructions(
        hasSelection: false,
        isAtEnd: false,
        centersInstructions: false
    )
    .preferredColorScheme(.dark)
}

#Preview("Adjust selection") {
    SubjectSelectionInstructions(
        hasSelection: true,
        isAtEnd: false,
        centersInstructions: false
    )
    .preferredColorScheme(.dark)
}

#Preview("Accessibility") {
    SubjectSelectionInstructions(
        hasSelection: true,
        isAtEnd: false,
        centersInstructions: false
    )
    .environment(\.dynamicTypeSize, .accessibility5)
    .preferredColorScheme(.dark)
}
