//
//  VisionObservationMapper.swift
//  Panlane
//
//  Created by Anton on 12/24/26.
//

import CoreGraphics
import Vision

nonisolated enum VisionObservationMapper {

    static func initialObservation(
        for selection: SubjectSelection
    ) -> DetectedObjectObservation {
        let rect = NormalizedRect(
            normalizedRect: selection.normalizedRect
        )

        return DetectedObjectObservation(
            boundingBox: rect.verticallyFlipped()
        )
    }

    static func normalizedVideoRect(
        from observation: DetectedObjectObservation
    ) -> CGRect {
        observation.boundingBox.verticallyFlipped().cgRect
    }
}
