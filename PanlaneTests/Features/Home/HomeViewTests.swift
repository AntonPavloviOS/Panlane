//
//  HomeViewTests.swift
//  PanlaneTests
//
//  Created by Anton on 1/1/27.
//

import CoreGraphics
import Testing
@testable import Panlane

@Suite("Home layout")
struct HomeViewTests {

    // MARK: - Tests

    @Test("Picture fills the width when the display is tall enough", arguments: [
        CGSize(width: 375, height: 728),
        CGSize(width: 402, height: 778),
        CGSize(width: 440, height: 860),
    ])
    func fillsWidth(size: CGSize) {
        #expect(HomeView.heroHeight(in: size) == size.width)
    }

    @Test("Picture leaves room for both actions on short displays", arguments: [
        CGSize(width: 375, height: 647),
        CGSize(width: 382, height: 644),
    ])
    func leavesRoomForActions(size: CGSize) {
        #expect(size.height - HomeView.heroHeight(in: size) == 330)
    }
}
