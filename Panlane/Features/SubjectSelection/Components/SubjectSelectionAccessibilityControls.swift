//
//  SubjectSelectionAccessibilityControls.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import Foundation
import SwiftUI

struct SubjectSelectionAccessibilityControls: View {

    // MARK: - Nested Types

    private enum Metrics {
        static let adjustmentStep: CGFloat = 0.02
    }

    // MARK: - Properties

    @Binding var selection: SubjectSelection?

    let minimumSize: CGSize
    let onPlaceBox: () -> Void

    // MARK: - Body

    var body: some View {
        if let rect = selection?.normalizedRect {
            adjustmentControls(for: rect)
        } else {
            Button(
                .subjectSelectionPlaceBox,
                action: onPlaceBox
            )
        }
    }

    // MARK: - Adjustment Controls

    private func adjustmentControls(
        for rect: CGRect
    ) -> some View {
        VStack {
            adjustableControl(
                .subjectSelectionHorizontalPosition,
                value: rect.minX
            ) { delta in
                move(dx: delta)
            }

            adjustableControl(
                .subjectSelectionVerticalPosition,
                value: rect.minY
            ) { delta in
                move(dy: delta)
            }

            adjustableControl(
                .subjectSelectionWidth,
                value: rect.width
            ) { delta in
                resize(dw: delta)
            }

            adjustableControl(
                .subjectSelectionHeight,
                value: rect.height
            ) { delta in
                resize(dh: delta)
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - Adjustable Control

    private func adjustableControl(
        _ title: LocalizedStringResource,
        value: CGFloat,
        onAdjust: @escaping (CGFloat) -> Void
    ) -> some View {
        Text(title)
            .accessibilityValue(
                Text(
                    Double(value),
                    format: .percent.precision(.fractionLength(0))
                )
            )
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment:
                    onAdjust(Metrics.adjustmentStep)

                case .decrement:
                    onAdjust(-Metrics.adjustmentStep)

                @unknown default:
                    break
                }
            }
    }

    // MARK: - Movement

    private func move(
        dx: CGFloat = 0,
        dy: CGFloat = 0
    ) {
        guard let current = selection else { return }

        selection = current.moved(
            by: CGSize(width: dx, height: dy)
        )
    }

    // MARK: - Resizing

    private func resize(
        dw: CGFloat = 0,
        dh: CGFloat = 0
    ) {
        guard let current = selection else { return }

        selection = current.resized(
            from: .bottomRight,
            by: CGSize(width: dw, height: dh),
            minimumSize: minimumSize
        )
    }
}
