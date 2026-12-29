//
//  ReframingModeControl.swift
//  Panlane
//
//  Created by Anton on 12/28/26.
//

import SwiftUI
import UIKit

/// A tap returns to the last crop. Its active segment also opens the format menu.
struct ReframingModeControl: View {

    // MARK: - Properties

    @Binding var mode: ReframingLayout.Mode
    @Binding var aspectRatio: ReframingAspectRatio
    let allowsComparison: Bool

    // MARK: - Private Properties

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize

    // MARK: - Computed Properties

    private var selectionColor: Color {
        colorScheme == .dark ? Color(uiColor: .systemGray3) : .white
    }

    // MARK: - Body

    var body: some View {
        let stack = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 0))
            : AnyLayout(HStackLayout(spacing: 0))

        stack {
            segment(.original, title: Text(.reframingPreviewOriginal))

            if mode == .reframed {
                formatMenu
            } else {
                segment(.reframed, title: Text(verbatim: aspectRatio.label))
            }

            if allowsComparison {
                segment(.compare, title: Text(.reframingPreviewCompare))
            }
        }
        .buttonStyle(.plain)
        .font(.subheadline.weight(.medium))
        .foregroundStyle(Color(.textPrimary))
        .padding(2)
        .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(.reframingPreviewMode))
    }

    // MARK: - Private Views

    private var formatMenu: some View {
        Menu {
            Picker(selection: $aspectRatio) {
                ForEach(ReframingAspectRatio.allCases, id: \.self) { ratio in
                    Text(verbatim: ratio.label).tag(ratio)
                }
            } label: {
                Text(.reframingPreviewFormat)
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 4) {
                Text(verbatim: aspectRatio.label)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? 44 : 36)
            .background(selectionColor, in: Capsule())
            .contentShape(Rectangle())
        }
        .menuIndicator(.hidden)
        .accessibilityLabel(Text(.reframingPreviewFormat))
        .accessibilityValue(Text(verbatim: aspectRatio.label))
        .accessibilityAddTraits(.isSelected)
    }

    // MARK: - Private Methods

    private func segment(_ value: ReframingLayout.Mode, title: Text) -> some View {
        Button {
            mode = value
        } label: {
            title
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? 44 : 36)
                .background(mode == value ? selectionColor : Color.clear, in: Capsule())
                .contentShape(Rectangle())
        }
        .accessibilityAddTraits(mode == value ? .isSelected : [])
    }
}
