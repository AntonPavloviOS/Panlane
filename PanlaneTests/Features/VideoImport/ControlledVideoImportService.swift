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

    typealias Response = CheckedContinuation<ImportedVideo, Never>

    private let channel = AsyncStream<Response>.makeStream()

    var requests: AsyncStream<Response> {
        channel.stream
    }

    @concurrent
    func importVideo(
        from item: PhotosPickerItem
    ) async throws -> ImportedVideo {
        await withCheckedContinuation { continuation in
            channel.continuation.yield(continuation)
        }
    }
}
