//
//  HomeScreen.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import PhotosUI
import SwiftUI

struct HomeScreen: View {
    @State private var isVideoPickerPresented = false
    @State private var selectedItem: PhotosPickerItem?

    var body: some View {
        HomeView(
            onChooseVideo: presentVideoPicker
        )
        .photosPicker(
            isPresented: $isVideoPickerPresented,
            selection: $selectedItem,
            matching: .videos,
            preferredItemEncoding: .current
        )
    }

    private func presentVideoPicker() {
        selectedItem = nil
        isVideoPickerPresented = true
    }
}

#Preview {
    HomeScreen()
}
