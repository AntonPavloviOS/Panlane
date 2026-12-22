//
//  VideoImporting.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import PhotosUI
import SwiftUI

nonisolated protocol VideoImporting: Sendable {
    @concurrent
    func importVideo(
        from item: PhotosPickerItem
    ) async throws -> ImportedVideo
}
