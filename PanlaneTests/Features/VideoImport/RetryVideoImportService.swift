//
//  RetryVideoImportService.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import Foundation
import PhotosUI
import SwiftUI

@testable import Panlane

actor RetryVideoImportService: VideoImporting {

    private let video: ImportedVideo

    private(set) var requests: [PhotosPickerItem] = []

    init(video: ImportedVideo) {
        self.video = video
    }

    @concurrent
    func importVideo(
        from item: PhotosPickerItem
    ) async throws -> ImportedVideo {
        try await respond(to: item)
    }

    private func respond(
        to item: PhotosPickerItem
    ) throws -> ImportedVideo {
        requests.append(item)

        if requests.count == 1 {
            throw URLError(.notConnectedToInternet)
        }

        return video
    }
}
