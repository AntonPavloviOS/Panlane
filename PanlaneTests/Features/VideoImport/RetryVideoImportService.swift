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

    // MARK: - Private Properties

    private let video: ImportedVideo

    // MARK: - Properties

    private(set) var requests: [PhotosPickerItem] = []

    // MARK: - Initialization

    init(video: ImportedVideo) {
        self.video = video
    }

    // MARK: - Methods

    @concurrent
    func importVideo(
        from item: PhotosPickerItem
    ) async throws -> ImportedVideo {
        try await respond(to: item)
    }

    // MARK: - Private Methods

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
