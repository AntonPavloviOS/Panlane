//
//  PanlaneUITests.swift
//  PanlaneUITests
//
//  Created by Anton on 12/21/26.
//

import XCTest

final class PanlaneUITests: XCTestCase {

    // MARK: - Lifecycle

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Tests

    @MainActor
    func testHomeOffersBothWaysToStart() {
        let app = XCUIApplication()
        app.launch()

        let chooseVideo = app.buttons["Choose video"]
        XCTAssertTrue(chooseVideo.waitForExistence(timeout: 10))
        XCTAssertTrue(chooseVideo.isHittable)
        XCTAssertTrue(app.buttons["Try sample video"].isHittable)
    }

    @MainActor
    func testAboutOpensAndCloses() {
        let app = XCUIApplication()
        app.launch()

        let about = app.buttons["home.about"]
        XCTAssertTrue(about.waitForExistence(timeout: 10))
        about.tap()

        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()

        about.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5))
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
