//
//  SubjectTrack.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

nonisolated struct SubjectTrack: Equatable, Sendable {

    // MARK: - Properties

    let selection: SubjectSelection
    let samples: [TrackingSample]

    // MARK: - Initialization

    init?(
        selection: SubjectSelection,
        samples: [TrackingSample]
    ) {
        guard !samples.isEmpty else {
            return nil
        }

        for (previous, current) in zip(samples, samples.dropFirst()) {
            guard previous.frameTime < current.frameTime else {
                return nil
            }
        }

        self.selection = selection
        self.samples = samples
    }
}
