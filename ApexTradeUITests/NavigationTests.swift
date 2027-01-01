import XCTest

final class NavigationTests: XCTestCase {
    @MainActor func testRangeAndUndo() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-drawing.favorites","Date and Price Range|Trend Line"]
        app.launchAuthorized()
        let range = app.buttons["quick.Date and Price Range"]
        XCTAssertTrue(range.waitForExistence(timeout:20))
        let plot = app.descendants(matching:.any)["chart.plot"].firstMatch
        XCTAssertTrue(plot.waitForExistence(timeout:10))
        if !app.staticTexts["LIVE"].waitForExistence(timeout:10) && app.buttons["Retry"].exists {
            throw XCTSkip("Public history unavailable")
        }
        range.tap()
        plot.coordinate(withNormalizedOffset:CGVector(dx:0.18,dy:0.32)).tap()
        plot.coordinate(withNormalizedOffset:CGVector(dx:0.63,dy:0.56)).tap()
        XCTAssertTrue(app.buttons["Duplicate"].waitForExistence(timeout:6))
        capture("Measurement")
        plot.coordinate(withNormalizedOffset:CGVector(dx:0.72,dy:0.17)).tap()
        XCTAssertTrue(range.waitForExistence(timeout:6))
        capture("Deselected")
        plot.coordinate(withNormalizedOffset:CGVector(dx:0.38,dy:0.46)).tap()
        XCTAssertTrue(app.buttons["Duplicate"].waitForExistence(timeout:6))
        app.buttons["Undo"].firstMatch.tap()
        XCTAssertTrue(range.waitForExistence(timeout:5))
        app.buttons["Redo"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Undo"].firstMatch.isEnabled)
    }

    @MainActor func testResearchPanel() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchAuthorized()
        let button = app.descendants(matching:.any)["chart.assistant"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout:10))
        let start = button.frame.midX
        let plot = app.descendants(matching:.any)["chart.plot"].firstMatch
        XCTAssertTrue(plot.waitForExistence(timeout:20))
        let target = plot.coordinate(withNormalizedOffset:CGVector(dx:start > 150 ? 0.08:0.73,dy:0.45))
        button.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5)).press(forDuration:0.35,thenDragTo:target,withVelocity:.slow,thenHoldForDuration:0.2)
        XCTAssertTrue(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == 'Idle'"),object:button)],timeout:12) == .completed)
        XCTAssertGreaterThan(abs(button.frame.midX-start),100)
        button.tap()
        let analyze = app.buttons["research.current"].firstMatch
        XCTAssertTrue(analyze.waitForExistence(timeout:10))
        analyze.tap()
        XCTAssertTrue(app.staticTexts["research.result"].firstMatch.waitForExistence(timeout:25))
        capture("Research")
    }

    @MainActor func testAccessWelcomeAndSession() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-testIntro","-stillIntro"]
        app.backgroundForRelaunch()
        app.launch()
        let finish = app.buttons["intro.finish"]
        XCTAssertTrue(finish.waitForExistence(timeout:20))
        // A separate process runs the app. Wait through the hold and fail on any transition.
        let automatic = XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == false"),object:finish)
        automatic.isInverted = true
        wait(for:[automatic],timeout:5)
        XCTAssertTrue(finish.exists)
        capture("Welcome")
        XCTAssertFalse(app.tabBars.buttons["Markets"].exists)
        finish.tap()
        XCTAssertTrue(app.staticTexts["Enter Invite Code"].waitForExistence(timeout:30))
        capture("Access")
        XCTAssertFalse(app.tabBars.buttons["Charts"].exists)
        for bad in ["wrong","Expired Fixture"] {
            app.submitInvite(bad)
            XCTAssertTrue(app.staticTexts["access.error"].waitForExistence(timeout:20))
            XCTAssertFalse(app.tabBars.buttons["Markets"].exists)
        }
        app.submitInvite("Simulator Access")
        let session = app.buttons["chart.session"].firstMatch
        XCTAssertTrue(session.waitForExistence(timeout:30))
        session.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout:10))
        capture("Session")
        app.buttons["Done"].tap()
        app.buttons["chart.news"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout:10))
        _ = app.staticTexts.matching(NSPredicate(format:"label BEGINSWITH 'Checked'")).firstMatch.waitForExistence(timeout:14)
        capture("Headlines")
        app.buttons["Done"].tap()
        app.backgroundForRelaunch()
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
        app.launchAuthorized()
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
        app.launchAuthorized()
        XCTAssertTrue(app.tabBars.buttons["Markets"].waitForExistence(timeout:25))
        app.tabBars.buttons["Markets"].tap()
        XCTAssertTrue(app.navigationBars["Markets"].waitForExistence(timeout:10))
        // Capture a market never opened by the user. Public exchanges may be inaccessible on CI.
        let sol = app.buttons["quote.SOL-USD"]
        if !sol.waitForExistence(timeout:12) {
            XCTAssertTrue(app.buttons["pending.SOL-USD"].exists)
        }
        capture("Markets")
        app.buttons["Calendar"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Upcoming"].firstMatch.waitForExistence(timeout:10))
        _ = app.staticTexts.matching(NSPredicate(format:"label BEGINSWITH 'Checked'")).firstMatch.waitForExistence(timeout:15)
        capture("Calendar")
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
        app.launchAuthorized()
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
extension XCUIApplication {
    @MainActor func submitInvite(_ code: String) {
        let field = secureTextFields["access.code"]
        XCTAssertTrue(field.waitForExistence(timeout:10))
        field.tap()
        field.typeText(code)
        let activate = buttons["Activate"].firstMatch
        if !activate.isHittable { swipeUp() }
        activate.tap()
    }
    @MainActor func backgroundForRelaunch() {
        if state == .runningForeground {
            XCUIDevice.shared.press(.home)
            _ = wait(for:.runningBackground,timeout:4)
        }
    }
    @MainActor func launchAuthorized() {
        backgroundForRelaunch()
        launch()
        if buttons["intro.finish"].waitForExistence(timeout:3) { buttons["intro.finish"].tap() }
        if !tabBars.buttons["Markets"].waitForExistence(timeout:3) {
            submitInvite("Simulator Access")
        }
        XCTAssertTrue(tabBars.buttons["Markets"].waitForExistence(timeout:20))
    }
}
