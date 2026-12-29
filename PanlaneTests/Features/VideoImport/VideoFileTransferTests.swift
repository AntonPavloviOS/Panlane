//
//  VideoFileTransferTests.swift
//  Panlane
//
//  Created by Anton on 12/22/26.
//

import Foundation
import Testing

@testable import Panlane

@Suite("Video File Transfer", .timeLimit(.minutes(1)))
struct VideoFileTransferTests {
    @Test
    func cancellationCancelsProgress() async {
        let progress = Progress(totalUnitCount: 1)
        let (started, continuation) = AsyncStream<Void>.makeStream()

        let task = Task {
            try await VideoFileTransfer.load { _ in
                continuation.yield(())
                continuation.finish()

                return progress
            }
        }

        var iterator = started.makeAsyncIterator()
        _ = await iterator.next()

        task.cancel()

        let result = await task.result

        #expect(progress.isCancelled)

        guard case .failure(let error) = result else {
            Issue.record("Expected transfer cancellation.")
            return
        }

        #expect(error is CancellationError)
    }
}
