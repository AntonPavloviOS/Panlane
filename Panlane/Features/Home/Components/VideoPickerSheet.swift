//
//  VideoPickerSheet.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import Photos
import PhotosUI
import SwiftUI

struct VideoPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selection: [PhotosPickerItem] = []

    let onConfirm: (PhotosPickerItem) -> Void

    private var selectedVideo: PhotosPickerItem? {
        selection.count == 1 ? selection.first : nil
    }

    var body: some View {
        NavigationStack {
            PhotosPicker(
                selection: $selection,
                selectionBehavior: .continuous,
                matching: .videos,
                preferredItemEncoding: .current,
                photoLibrary: .shared()
            ) {
                Text(.homeChooseVideo)
            }
            .photosPickerStyle(.inline)
            .photosPickerDisabledCapabilities(.selectionActions)
            .photosPickerAccessoryVisibility(.hidden, edges: .top)
            .navigationTitle(Text(.homeChooseVideo))
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selection) { previous, current in
                handleSelectionChange(
                    from: previous,
                    to: current
                )
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text(.commonCancel)
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        confirmSelection()
                    } label: {
                        Text(.videoImportConfirm)
                    }
                    .disabled(selectedVideo == nil)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func handleSelectionChange(
        from previous: [PhotosPickerItem],
        to current: [PhotosPickerItem]
    ) {
        guard current.count > 1 else { return }

        guard previous.count == 1,
              let previousID = previous.first?.itemIdentifier else {
            selection.removeAll()
            return
        }

        let addedItems = current.filter {
            $0.itemIdentifier != previousID
        }

        selection = addedItems.count == 1 ? addedItems : []
    }

    private func confirmSelection() {
        guard let selectedVideo else { return }

        onConfirm(selectedVideo)
        dismiss()
    }
}

#Preview {
    VideoPickerSheet { _ in }
}
