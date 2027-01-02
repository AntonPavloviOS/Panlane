//
//  SplitLayoutTests.swift
//  PanlaneTests
//
//  Created by Anton on 1/1/27.
//

import SwiftUI
import Testing
@testable import Panlane

@Suite("Split layout")
struct SplitLayoutTests {

    // MARK: - Tests

    @Test("Halves meet at the center of the display", arguments: [
        EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84),
        EdgeInsets(top: 0, leading: 84, bottom: 34, trailing: 0),
    ])
    func splitsAtDisplayCenter(insets: EdgeInsets) throws {
        let width = try #require(
            SplitLayout.leadingWidth(in: CGSize(width: 867, height: 635), insets: insets)
        )

        #expect(insets.leading + width == 475.5)
    }

    @Test("Displays taller than they are wide keep one column", arguments: [
        CGSize(width: 382, height: 644),
        CGSize(width: 402, height: 778),
        CGSize(width: 669, height: 857),
    ])
    func keepsOneColumn(size: CGSize) {
        #expect(SplitLayout.leadingWidth(in: size, insets: EdgeInsets()) == nil)
    }
}
