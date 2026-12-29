//
//  SubjectSelectionOverlay.swift
//  Panlane
//
//  Created by Anton on 12/23/26.
//

import Foundation
import SwiftUI

struct SubjectSelectionOverlay: View {

    // MARK: - Properties

    let mapper: VideoCoordinateMapper

    @Binding var selection: SubjectSelection?

    let onSelect: (CGRect) -> Void

    // MARK: - Private Properties

    @GestureState private var dragPreview: SubjectSelection?

    // MARK: - Computed Properties

    private var normalizedMinimumBoxSize: CGSize {
        let rect = mapper.videoRect
        let side = CGFloat(Metrics.minimumSelectionSide)

        return CGSize(
            width: min(1, side / rect.width),
            height: min(1, side / rect.height)
        )
    }

    // MARK: - Metrics

    private enum Metrics {
        static let initialSizeRatio: CGFloat = 0.25
        static let minimumInitialSide: CGFloat = 56
        static let minimumSelectionSide: CGFloat = 44
        static let borderWidth: CGFloat = 2
        static let handleDiameter: CGFloat = 12
        static let minimumDragDistance: CGFloat = 4
    }

    // MARK: - Drag Target

    private enum DragTarget {
        case move
        case resize(SubjectSelection.Corner)
    }

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .gesture(interactionGesture)

            if let selection,
               let rect = mapper.displayRect(
                   from: (dragPreview ?? selection).normalizedRect
               ) {
                selectionBox(in: rect)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityRepresentation {
            SubjectSelectionAccessibilityControls(
                selection: $selection,
                minimumSize: normalizedMinimumBoxSize
            ) {
                let rect = mapper.videoRect

                select(
                    at: CGPoint(
                        x: rect.midX,
                        y: rect.midY
                    )
                )
            }
        }
    }

    // MARK: - Selection Box

    @ViewBuilder
    private func selectionBox(in rect: CGRect) -> some View {
        Rectangle()
            .strokeBorder(
                Color.accentColor,
                lineWidth: Metrics.borderWidth
            )
            .frame(
                width: rect.width,
                height: rect.height
            )
            .position(
                x: rect.midX,
                y: rect.midY
            )

        ForEach(SubjectSelection.Corner.allCases, id: \.self) { corner in
            cornerHandle(corner, in: rect)
        }
    }

    // MARK: - Corner Handles

    private func cornerHandle(
        _ corner: SubjectSelection.Corner,
        in rect: CGRect
    ) -> some View {
        let diameter = handleDiameter(in: rect)

        return Circle()
            .fill(.white)
            .frame(
                width: diameter,
                height: diameter
            )
            .shadow(
                color: .black.opacity(0.25),
                radius: 2
            )
            .position(
                handlePosition(
                    for: corner,
                    in: rect
                )
            )
    }

    private func handleDiameter(in rect: CGRect) -> CGFloat {
        min(
            Metrics.handleDiameter,
            rect.width,
            rect.height
        )
    }

    private func handlePosition(
        for corner: SubjectSelection.Corner,
        in rect: CGRect
    ) -> CGPoint {
        let bounds = mapper.videoRect
        let radius = handleDiameter(in: rect) / 2

        let isLeft = corner == .topLeft ||
            corner == .bottomLeft

        let isTop = corner == .topLeft ||
            corner == .topRight

        let x = isLeft ? rect.minX : rect.maxX
        let y = isTop ? rect.minY : rect.maxY

        return CGPoint(
            x: min(
                max(x, bounds.minX + radius),
                bounds.maxX - radius
            ),
            y: min(
                max(y, bounds.minY + radius),
                bounds.maxY - radius
            )
        )
    }

    // MARK: - Gestures

    private var interactionGesture: some Gesture {
        let drag = DragGesture(
            minimumDistance: Metrics.minimumDragDistance,
            coordinateSpace: .local
        )
        .updating($dragPreview) { value, preview, transaction in
            transaction.disablesAnimations = true

            preview = updatedSelection(for: value)
        }
        .onEnded { value in
            guard let updated = updatedSelection(for: value) else {
                return
            }

            selection = updated
        }

        let tap = SpatialTapGesture(
            coordinateSpace: .local
        )
        .onEnded { value in
            guard dragTarget(at: value.location) == nil else {
                return
            }

            select(at: value.location)
        }

        return drag.exclusively(before: tap)
    }

    // MARK: - Drag Handling

    private func updatedSelection(
        for value: DragGesture.Value
    ) -> SubjectSelection? {
        guard let selection,
              let target = dragTarget(at: value.startLocation) else {
            return nil
        }

        let videoRect = mapper.videoRect

        let translation = CGSize(
            width: value.translation.width / videoRect.width,
            height: value.translation.height / videoRect.height
        )

        switch target {
        case .move:
            return selection.moved(by: translation)

        case .resize(let corner):
            let minimumSize = CGSize(
                width: Metrics.minimumSelectionSide / videoRect.width,
                height: Metrics.minimumSelectionSide / videoRect.height
            )

            return selection.resized(
                from: corner,
                by: translation,
                minimumSize: minimumSize
            )
        }
    }

    // MARK: - Hit Testing

    private func dragTarget(
        at point: CGPoint
    ) -> DragTarget? {
        guard let selection,
              mapper.normalizedPoint(from: point) != nil,
              let rect = mapper.displayRect(
                  from: selection.normalizedRect
              ) else {
            return nil
        }

        let isInside = rect.contains(point)

        var target: DragTarget? = isInside ? .move : nil

        var minimumDistance = LayoutMetrics.minimumTapTarget / 2

        if isInside {
            let centerDistance = hypot(
                point.x - rect.midX,
                point.y - rect.midY
            )

            minimumDistance = min(
                minimumDistance,
                centerDistance
            )
        }

        for corner in SubjectSelection.Corner.allCases {
            let position = handlePosition(
                for: corner,
                in: rect
            )

            let distance = hypot(
                point.x - position.x,
                point.y - position.y
            )

            if distance < minimumDistance {
                minimumDistance = distance
                target = .resize(corner)
            }
        }

        return target
    }

    // MARK: - Selection

    private func select(at point: CGPoint) {
        let videoRect = mapper.videoRect

        let size = CGSize(
            width: max(
                videoRect.width * Metrics.initialSizeRatio,
                Metrics.minimumInitialSide
            ),
            height: max(
                videoRect.height * Metrics.initialSizeRatio,
                Metrics.minimumInitialSide
            )
        )

        guard let rect = mapper.normalizedRect(
            centeredAt: point,
            displaySize: size
        ) else {
            return
        }

        onSelect(rect)
    }
}
