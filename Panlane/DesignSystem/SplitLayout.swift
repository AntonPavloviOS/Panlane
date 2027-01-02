//
//  SplitLayout.swift
//  Panlane
//
//  Created by Anton on 1/1/27.
//

import SwiftUI

nonisolated enum SplitLayout {
    static func leadingWidth(in size: CGSize, insets: EdgeInsets) -> CGFloat? {
        guard size.width > size.height else {
            return nil
        }

        let displayWidth = insets.leading + size.width + insets.trailing
        return displayWidth / 2 - insets.leading
    }
}

extension GeometryProxy {
    var splitLeadingWidth: CGFloat? {
        SplitLayout.leadingWidth(in: size, insets: safeAreaInsets)
    }

    var insetSides: Edge.Set {
        var sides: Edge.Set = []

        if safeAreaInsets.leading > 0 {
            sides.insert(.leading)
        }

        if safeAreaInsets.trailing > 0 {
            sides.insert(.trailing)
        }

        return sides
    }
}
