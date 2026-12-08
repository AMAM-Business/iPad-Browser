import XCTest

final class BrowserUITests: XCTestCase {
    @MainActor
    func testLaunchNavigateScrollAndGoBack() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        let address = app.textFields["Search or enter website"]
        XCTAssertTrue(address.waitForExistence(timeout: 20), "Browser must finish preparing its WebKit filter.")
        address.tap()
        address.typeText("http://localhost:18765/\n")

        let page = app.webViews.firstMatch
        let heading = page.staticTexts["Browser scroll fixture"]
        XCTAssertTrue(heading.waitForExistence(timeout: 20), "The browser must load and render the fixture.")

        let next = page.links["Open second page"]
        XCTAssertFalse(next.isHittable, "The destination link must start below the fold.")
        for _ in 0..<6 {
            if next.isHittable { break }
            page.swipeUp()
        }
        XCTAssertTrue(next.isHittable, "Scrolling must bring the destination link onscreen.")
        next.tap()
        XCTAssertTrue(page.staticTexts["Second page loaded"].waitForExistence(timeout: 10))

        app.buttons["Back"].tap()
        XCTAssertTrue(heading.waitForExistence(timeout: 10))
    }
}
