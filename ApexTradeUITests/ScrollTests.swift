import XCTest

final class ScrollTests: XCTestCase {
    @MainActor func testMarketsScroll() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launchAuthorized()
        let markets = app.tabBars.buttons["Markets"]
        XCTAssertTrue(markets.waitForExistence(timeout:25))
        markets.tap()
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout:15))
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics:[XCTClockMetric(),XCTOSSignpostMetric.scrollingAndDecelerationMetric],options:options) {
            list.swipeUp()
            list.swipeDown()
        }
    }
}
