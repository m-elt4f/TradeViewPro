import XCTest

final class NavigationTests: XCTestCase {
    @MainActor func testWelcomeAndSession() throws {
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-testIntro","-stillIntro"]
        app.launch()
        let finish = app.buttons["intro.finish"]
        XCTAssertTrue(finish.waitForExistence(timeout:20))
        capture("Welcome")
        finish.tap()
        let session = app.buttons["chart.session"].firstMatch
        XCTAssertTrue(session.waitForExistence(timeout:12))
        session.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout:10))
        capture("Session")
        app.buttons["Done"].tap()
        app.buttons["chart.news"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout:10))
        capture("Headlines")
        app.buttons["Done"].tap()
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(session.waitForExistence(timeout:15))
        XCTAssertFalse(finish.exists)
    }

    @MainActor func testPanInspectDrawAndDuplicate() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        if app.buttons["intro.finish"].waitForExistence(timeout:2) { app.buttons["intro.finish"].tap() }
        let trend = app.buttons["quick.Trend Line"]
        XCTAssertTrue(trend.waitForExistence(timeout:25))
        let plot = app.descendants(matching:.any)["chart.plot"].firstMatch
        XCTAssertTrue(plot.waitForExistence(timeout:10))
        if !app.staticTexts["LIVE"].waitForExistence(timeout:10) && app.buttons["Retry"].exists {
            throw XCTSkip("Public history unavailable")
        }
        func location(_ x: CGFloat,_ y: CGFloat) -> XCUICoordinate {
            plot.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y))
        }
        plot.pinch(withScale:1.45,velocity:1.5)
        location(0.3,0.4).press(forDuration:0.05,thenDragTo:location(0.55,0.4))
        location(0.45,0.45).press(forDuration:0.6)
        XCTAssertEqual(plot.value as? String,"Inspecting candle")
        capture("Crosshair")
        location(0.4,0.4).tap()
        trend.tap()
        location(0.25,0.45).tap()
        location(0.64,0.28).tap()
        let duplicate = app.buttons["Duplicate"]
        XCTAssertTrue(duplicate.waitForExistence(timeout:6))
        location(0.25,0.45).press(forDuration:0.05,thenDragTo:location(0.35,0.39))
        duplicate.tap()
        capture("Drawing")
        app.buttons["Delete"].tap()
        XCTAssertTrue(trend.waitForExistence(timeout:5))
    }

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
        if app.buttons["intro.finish"].waitForExistence(timeout:2) { app.buttons["intro.finish"].tap() }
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
