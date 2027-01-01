import XCTest

final class NavigationTests: XCTestCase {
    @MainActor func testMarketNavigation() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Markets"].waitForExistence(timeout:25))
        app.tabBars.buttons["Markets"].tap()
        XCTAssertTrue(app.navigationBars["Markets"].waitForExistence(timeout:10))
        // Capture a market never opened by the user. Public exchanges may be inaccessible on CI.
        let sol = app.buttons["quote.SOL-USD"]
        if !sol.waitForExistence(timeout:12) {
            XCTAssertTrue(app.buttons["pending.SOL-USD"].exists)
        }
        capture("Markets")
        app.buttons["Heatmap"].tap()
        capture("Heatmap")
        app.tabBars.buttons["Watchlist"].tap()
        XCTAssertTrue(app.navigationBars["Watchlist"].waitForExistence(timeout:8))
        capture("Watchlist")
    }

    @MainActor func testChartAndTools() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        app.launch()
        let tools = app.tabBars.buttons["Tools"]
        XCTAssertTrue(tools.waitForExistence(timeout:25))
        let controls = app.buttons["Chart controls"]
        XCTAssertTrue(controls.waitForExistence(timeout:10))
        _ = app.staticTexts["LIVE"].waitForExistence(timeout:8)
        capture("Portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(controls.waitForExistence(timeout:10))
        XCTAssertGreaterThan(app.windows.firstMatch.frame.width,app.windows.firstMatch.frame.height)
        capture("Landscape")
        XCUIDevice.shared.orientation = .portrait
        tools.tap()
        XCTAssertTrue(app.navigationBars["Tools"].waitForExistence(timeout:8))
        capture("Tools")
        app.tabBars.buttons["Charts"].tap()
        controls.tap()
        XCTAssertTrue(app.navigationBars["Chart controls"].waitForExistence(timeout:8))
        capture("Controls")
    }

    @MainActor private func capture(_ name: String) {
        let image = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }
}
