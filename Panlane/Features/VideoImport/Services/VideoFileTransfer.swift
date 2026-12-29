//
//  VideoFileTransfer.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import Foundation

nonisolated enum VideoFileTransfer {

    // MARK: - Nested Types

    typealias Output = Result<TemporaryVideoFile?, any Error>
    typealias Completion = @Sendable (Output) -> Void

    // MARK: - Methods

    static func load(
        _ start: @Sendable (@escaping Completion) -> Progress
    ) async throws -> TemporaryVideoFile {
        try Task.checkCancellation()

        let (stream, continuation) = AsyncStream<Output>.makeStream(
            bufferingPolicy: .bufferingOldest(1)
        )

        let progress = start { result in
            continuation.yield(result)
            continuation.finish()
        }

        let result = await withTaskCancellationHandler {
            var iterator = stream.makeAsyncIterator()
            return await iterator.next()
        } onCancel: {
            continuation.finish()
            progress.cancel()
        }

        try Task.checkCancellation()

        guard let result else {
            throw CancellationError()
        }

        guard let file = try result.get() else {
            throw VideoImportError.unsupportedRepresentation
        }

        return file
    }
}
