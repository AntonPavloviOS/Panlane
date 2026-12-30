//
//  PanlaneApp.swift
//  Panlane
//
//  Created by Anton on 12/21/26.
//

import SwiftUI

@main
struct PanlaneApp: App {
    var body: some Scene {
        WindowGroup {
            HomeScreen()
                .task(priority: .utility) {
                    await TemporaryVideoStore.shared.cleanUpOnce()
                }
        }
    }
}
