//
//  VideoImportServiceStub.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import PhotosUI
import SwiftUI

@testable import Panlane

nonisolated struct VideoImportServiceStub: VideoImporting {

    // MARK: - Properties

    let result: Result<ImportedVideo, any Error>

    // MARK: - Methods

    @concurrent
    func importVideo(
        from item: PhotosPickerItem
    ) async throws -> ImportedVideo {
        try result.get()
    }
}
