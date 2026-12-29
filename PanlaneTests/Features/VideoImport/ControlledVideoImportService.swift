//
//  ControlledVideoImportService.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import PhotosUI
import SwiftUI

@testable import Panlane

nonisolated struct ControlledVideoImportService: VideoImporting {

    // MARK: - Nested Types

    typealias Response = CheckedContinuation<ImportedVideo, Never>

    // MARK: - Private Properties

    private let channel = AsyncStream<Response>.makeStream()

    // MARK: - Computed Properties

    var requests: AsyncStream<Response> {
        channel.stream
    }

    // MARK: - Methods

    @concurrent
    func importVideo(
        from item: PhotosPickerItem
    ) async throws -> ImportedVideo {
        await withCheckedContinuation { continuation in
            channel.continuation.yield(continuation)
        }
    }
}
