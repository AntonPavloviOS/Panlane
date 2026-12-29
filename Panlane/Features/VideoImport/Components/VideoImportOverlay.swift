//
//  VideoImportOverlay.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import SwiftUI

struct VideoImportOverlay: View {

    // MARK: - Properties

    let onCancel: () -> Void

    // MARK: - Body

    var body: some View {
        ZStack {
            Color(.appBackground)
                .opacity(0.88)
                .ignoresSafeArea()

            VStack(spacing: Spacing.small) {
                ProgressView {
                    Text(.videoImportLoading)
                        .font(Typography.body)
                        .foregroundStyle(Color(.textPrimary))
                        .multilineTextAlignment(.center)
                }
                .controlSize(.large)
                .tint(Color.accentColor)

                Button(action: onCancel) {
                    Text(.commonCancel)
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding()
        }
    }
}

// MARK: - Previews

#Preview("Video Import") {
    ZStack {
        Color(.appBackground)
            .ignoresSafeArea()

        VideoImportOverlay(onCancel: {})
    }
    .preferredColorScheme(.dark)
}

#Preview("Video Import - Accessibility") {
    ZStack {
        Color(.appBackground)
            .ignoresSafeArea()

        VideoImportOverlay(onCancel: {})
    }
    .preferredColorScheme(.dark)
    .environment(\.dynamicTypeSize, .accessibility5)
}
