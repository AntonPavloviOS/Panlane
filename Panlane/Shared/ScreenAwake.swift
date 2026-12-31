//
//  ScreenAwake.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import SwiftUI
import UIKit

extension View {
    func keepsScreenAwake(while isWorking: Bool) -> some View {
        modifier(ScreenAwake(isWorking: isWorking))
    }
}

private struct ScreenAwake: ViewModifier {

    // MARK: - Properties

    let isWorking: Bool

    // MARK: - Methods

    func body(content: Content) -> some View {
        content
            .onChange(of: isWorking, initial: true) { _, isWorking in
                UIApplication.shared.isIdleTimerDisabled = isWorking
            }
            .onDisappear {
                UIApplication.shared.isIdleTimerDisabled = false
            }
    }
}
