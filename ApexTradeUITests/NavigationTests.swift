import XCTest

final class NavigationTests: XCTestCase {
    @MainActor func testExpandableMenus() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-drawing.favorites","Trend Line|Horizontal Line|Rectangle"]
        app.launchAuthorized()
        let screen = app.windows.firstMatch
        var reference:CGFloat = 0
        var pitch:CGFloat = 0
        for (id,title,shot) in [("chart.more","Chart tools","ToolsMenu"),("chart.draw","Drawings","DrawMenu"),("chart.indicators","Indicators","StudyMenu")] {
            let button = app.buttons[id].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout:15))
            button.tap()
            let nav = app.navigationBars[title].firstMatch
            XCTAssertTrue(nav.waitForExistence(timeout:12))
            let top = nav.frame.minY
            XCTAssertGreaterThan(top,screen.frame.height*0.16)
            if reference == 0 { reference = top }
            XCTAssertEqual(top,reference,accuracy:8)
            let labels = title == "Chart tools" ? ["Chart controls","Replay practice"] : ["Trend Line","Horizontal Line"]
            if title != "Indicators" {
                let first = app.buttons[labels[0]].firstMatch
                let second = app.buttons[labels[1]].firstMatch
                XCTAssertTrue(second.waitForExistence(timeout:8))
                let spacing = second.frame.midY-first.frame.midY
                if pitch == 0 { pitch = spacing }
                print("Menu pitch",title,spacing,"top",top)
                XCTAssertEqual(spacing,pitch,accuracy:4)
                XCTAssertGreaterThanOrEqual(spacing,44)
            } else {
                let width = app.buttons["param.Width.plus"].firstMatch
                let period = app.buttons["param.Period.plus"].firstMatch
                XCTAssertTrue(period.waitForExistence(timeout:8))
                XCTAssertEqual(width.frame.midX,period.frame.midX,accuracy:2)
                XCTAssertGreaterThanOrEqual(period.frame.minY,width.frame.maxY)
                XCTAssertLessThanOrEqual(period.frame.midY-width.frame.midY,52)
                print("Menu pitch",title,period.frame.midY-width.frame.midY,"top",top)
            }
            capture(shot)
            let handle = nav.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.4))
            handle.press(forDuration:0.1,thenDragTo:screen.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.035)))
            XCTAssertLessThan(nav.frame.minY,top-60)
            capture(shot+"Tall")
            nav.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.4)).press(forDuration:0.1,thenDragTo:screen.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:(top+15)/screen.frame.height)),withVelocity:.slow,thenHoldForDuration:0.4)
            XCTAssertEqual(nav.frame.minY,top,accuracy:8)
            app.buttons["Done"].firstMatch.tap()
            XCTAssertTrue(nav.waitForNonExistence(timeout:10))
        }
    }

    @MainActor func testFuturePosition() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-drawing.favorites","Long Position|Trend Line"]
        app.launchAuthorized()
        let plot = app.descendants(matching:.any)["chart.plot"].firstMatch
        XCTAssertTrue(plot.waitForExistence(timeout:25))
        _ = app.staticTexts["LIVE"].waitForExistence(timeout:10)
        func point(_ x:CGFloat,_ y:CGFloat) -> XCUICoordinate {
            plot.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y))
        }
        point(0.66,0.35).press(forDuration:0.05,thenDragTo:point(0.29,0.35),withVelocity:.slow,thenHoldForDuration:0.45)
        capture("FutureEdge")
        point(0.70,0.28).press(forDuration:0.6)
        XCTAssertEqual(plot.value as? String,"Inspecting candle")
        capture("FutureCursor")
        for _ in 0..<3 {
            point(0.77,0.35).press(forDuration:0.05,thenDragTo:point(0.08,0.35),withVelocity:.slow,thenHoldForDuration:0.35)
            if plot.value as? String == "Future space" { break }
        }
        XCTAssertEqual(plot.value as? String,"Future space")
        app.more("Drawing favorites")
        app.buttons["quick.Long Position"].firstMatch.tap()
        point(0.15,0.36).tap()
        point(0.63,0.51).tap()
        point(0.63,0.16).tap()
        XCTAssertTrue(app.buttons["drawing.ratio"].firstMatch.waitForExistence(timeout:10))
        point(0.63,0.16).press(forDuration:0.5,thenDragTo:point(0.69,0.11))
        capture("FuturePosition")
        app.buttons["Delete"].firstMatch.tap()
        let latest = app.buttons["chart.latest"].firstMatch
        XCTAssertTrue(latest.waitForExistence(timeout:8))
        latest.tap()
        XCTAssertTrue(latest.waitForNonExistence(timeout:10))
        XCTAssertNotEqual(plot.value as? String,"Future space")
    }

    @MainActor func testStudyControlsAreIndependent() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchAuthorized()
        app.buttons["chart.indicators"].firstMatch.tap()
        let width = app.buttons["param.Width.plus"].firstMatch
        let period = app.buttons["param.Period.plus"].firstMatch
        XCTAssertTrue(width.waitForExistence(timeout:15))
        XCTAssertTrue(period.waitForExistence(timeout:10))
        XCTAssertGreaterThanOrEqual(period.frame.minY,width.frame.maxY)
        let w = app.staticTexts["param.Width.value"].firstMatch
        let p = app.staticTexts["param.Period.value"].firstMatch
        let start = w.label, initial = p.label
        width.tap()
        XCTAssertNotEqual(w.label,start)
        XCTAssertEqual(p.label,initial)
        period.tap()
        XCTAssertNotEqual(p.label,initial)
        capture("Parameters")
        app.buttons["param.Width.minus"].firstMatch.tap()
        app.buttons["param.Period.minus"].firstMatch.tap()
        XCTAssertEqual(w.label,start)
        XCTAssertEqual(p.label,initial)
    }

    @MainActor func testAnimatedIntroWaitsForContinue() {
        let app = XCUIApplication()
        app.launchArguments = ["-testIntro"]
        app.launch()
        let finish = app.buttons["intro.finish"]
        XCTAssertTrue(finish.waitForExistence(timeout:20))
        let next = XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == true"),object:app.secureTextFields["access.code"])
        next.isInverted = true
        wait(for:[next],timeout:5)
        capture("Cinematic")
        XCTAssertTrue(finish.isHittable)
        XCTAssertFalse(app.tabBars.buttons["Trade"].exists)
        finish.tap()
        XCTAssertTrue(app.secureTextFields["access.code"].waitForExistence(timeout:15))
        app.submitInvite("Simulator Access")
        XCTAssertTrue(app.tabBars.buttons["Charts"].waitForExistence(timeout:25))
    }

    @MainActor func testCustomEditorAndDemoModes() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launchAuthorized()
        app.buttons["chart.indicators"].firstMatch.tap()
        let custom = app.buttons["indicator.custom"].firstMatch
        XCTAssertTrue(custom.waitForExistence(timeout:12))
        custom.tap()
        let preview = app.buttons["Validate & Preview"].firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout:12))
        preview.tap()
        XCTAssertTrue(app.staticTexts["script.status"].firstMatch.waitForExistence(timeout:12))
        capture("Script preview")
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(custom.waitForExistence(timeout:10))
        app.buttons["Done"].firstMatch.tap()
        app.tabBars.buttons["Trade"].firstMatch.tap()
        let futures = app.buttons["Futures"].firstMatch
        XCTAssertTrue(futures.waitForExistence(timeout:10))
        futures.tap()
        func ticket(_ mode:String) {
            let newOrder = app.buttons["demo.order"].firstMatch
            XCTAssertTrue(newOrder.waitForExistence(timeout:10))
            XCTAssertEqual(newOrder.label,"New Order")
            XCTAssertLessThan(newOrder.frame.height,70)
            newOrder.tap()
            let title = app.navigationBars["DEMO · "+mode].firstMatch
            XCTAssertTrue(title.waitForExistence(timeout:12))
            capture(mode+" ticket")
            app.buttons["Cancel"].firstMatch.tap()
            XCTAssertTrue(title.waitForNonExistence(timeout:12))
        }
        capture("Futures")
        ticket("Futures")
        app.buttons["Spot"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["SPOT · VIRTUAL PORTFOLIO"].firstMatch.waitForExistence(timeout:10))
        capture("Spot")
        ticket("Spot")
    }

    @MainActor func testRangeAndUndo() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-drawing.favorites","Date and Price Range|Trend Line","-drawing.wicks","NO"]
        app.launchAuthorized()
        _ = app.staticTexts["LIVE"].waitForExistence(timeout:8)
        app.more("Drawing favorites")
        let range = app.buttons["quick.Date and Price Range"]
        XCTAssertTrue(range.waitForExistence(timeout:20))
        let plot = app.descendants(matching:.any)["chart.plot"].firstMatch
        XCTAssertTrue(plot.waitForExistence(timeout:10))
        if app.staticTexts["No data"].exists && app.buttons["Retry"].exists {
            throw XCTSkip("Public history unavailable")
        }
        range.tap()
        plot.coordinate(withNormalizedOffset:CGVector(dx:0.18,dy:0.32)).tap()
        plot.coordinate(withNormalizedOffset:CGVector(dx:0.63,dy:0.56)).tap()
        XCTAssertTrue(app.buttons["Duplicate"].waitForExistence(timeout:6))
        capture("Measurement")
        let grip = plot.coordinate(withNormalizedOffset:CGVector(dx:0.63,dy:0.56))
        grip.press(forDuration:0.55,thenDragTo:plot.coordinate(withNormalizedOffset:CGVector(dx:0.62,dy:0.54)))
        XCTAssertFalse(app.descendants(matching:.any)["drawing.loupe"].firstMatch.exists)
        XCTAssertTrue(app.buttons["Duplicate"].firstMatch.exists)
        plot.coordinate(withNormalizedOffset:CGVector(dx:0.72,dy:0.17)).tap()
        XCTAssertTrue(app.buttons["chart.draw"].waitForExistence(timeout:8))
        capture("Deselected")
        plot.coordinate(withNormalizedOffset:CGVector(dx:0.38,dy:0.46)).tap()
        XCTAssertTrue(app.buttons["Duplicate"].waitForExistence(timeout:6))
        app.buttons["Undo"].firstMatch.tap()
        app.more("Redo")
        XCTAssertTrue(app.buttons["Redo"].firstMatch.waitForNonExistence(timeout:12))
        app.openMore()
        XCTAssertTrue(app.buttons["Undo"].firstMatch.isEnabled)
    }

    @MainActor func testResearchPanel() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchAuthorized()
        let button = app.descendants(matching:.any)["chart.assistant"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout:10))
        let start = button.frame.midX
        capture("Awake")
        let plot = app.descendants(matching:.any)["chart.plot"].firstMatch
        XCTAssertTrue(plot.waitForExistence(timeout:20))
        let target = plot.coordinate(withNormalizedOffset:CGVector(dx:start > 200 ? 0.32:0.76,dy:0.82))
        button.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5)).press(forDuration:0.35,thenDragTo:target,withVelocity:.slow,thenHoldForDuration:0.2)
        XCTAssertTrue(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == 'Idle'"),object:button)],timeout:12) == .completed)
        capture("Sleeping")
        XCTAssertGreaterThan(abs(button.frame.midX-start),70)
        XCTAssertEqual(button.frame.midX,target.screenPoint.x,accuracy:26)
        XCTAssertEqual(button.frame.midY,target.screenPoint.y,accuracy:26)
        button.tap()
        let analyze = app.buttons["research.current"].firstMatch
        XCTAssertTrue(analyze.waitForExistence(timeout:10))
        XCTAssertTrue(app.staticTexts["Baymax"].firstMatch.exists)
        let language = app.buttons["research.language"].firstMatch
        if language.label != "EN" { language.tap() }
        XCTAssertEqual(language.label,"EN")
        capture("Chat")
        let analysisStart = ProcessInfo.processInfo.systemUptime
        analyze.tap()
        XCTAssertTrue(app.staticTexts["research.result"].firstMatch.waitForExistence(timeout:25))
        print("UI elapsed chat submit to accessible result",ProcessInfo.processInfo.systemUptime-analysisStart)
        capture("Research")
        XCTAssertTrue(app.buttons["research.photo"].firstMatch.exists)
        app.buttons["research.close"].firstMatch.tap()
        XCTAssertTrue(button.waitForExistence(timeout:12))
        XCTAssertEqual(button.value as? String,"Active")
        XCTAssertTrue(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == 'Idle'"),object:button)],timeout:14) == .completed)
        button.tap()
        XCTAssertTrue(app.staticTexts["research.result"].firstMatch.waitForExistence(timeout:15))
        let input = app.descendants(matching:.any)["research.prompt"].firstMatch
        language.tap()
        XCTAssertEqual(language.label,"دری")
        input.tap()
        input.typeText("15m")
        capture("Composer")
        app.buttons["research.send"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format:"label == '15m'")).firstMatch.waitForExistence(timeout:15))
        let followup = app.staticTexts.matching(NSPredicate(format:"identifier == 'research.result' AND (label CONTAINS '15m' OR label CONTAINS 'Image or market data unavailable' OR label CONTAINS 'Chart commands only')")).firstMatch
        XCTAssertTrue(followup.waitForExistence(timeout:30))
        capture("Followup")
        let volume = app.buttons["Volume"].firstMatch
        XCTAssertTrue(volume.waitForExistence(timeout:10))
        volume.tap()
        let toggle = app.buttons["research.language"].firstMatch
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"enabled == true"),object:toggle)],timeout:30),.completed)
        capture("VolumeEN")
        toggle.tap()
        let why = app.buttons["چرا؟"].firstMatch
        XCTAssertTrue(why.waitForExistence(timeout:10))
        why.tap()
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"enabled == true"),object:toggle)],timeout:30),.completed)
        capture("WhyFA")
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
        XCTAssertFalse(app.buttons["Skip animation"].exists)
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
        _ = app.staticTexts["LIVE"].waitForExistence(timeout:12)
        XCTAssertTrue(session.isHittable)
        session.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout:15))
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
        XCTAssertFalse(app.secureTextFields["access.code"].exists)
    }

    @MainActor func testPanInspectDrawAndDuplicate() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments.append("-profileChart")
        app.launchAuthorized()
        let trend = app.buttons["quick.Trend Line"]
        XCTAssertTrue(app.buttons["chart.draw"].waitForExistence(timeout:25))
        let plot = app.descendants(matching:.any)["chart.plot"].firstMatch
        XCTAssertTrue(plot.waitForExistence(timeout:10))
        if !app.staticTexts["LIVE"].waitForExistence(timeout:10) && app.buttons["Retry"].exists {
            throw XCTSkip("Public history unavailable")
        }
        func location(_ x: CGFloat,_ y: CGFloat) -> XCUICoordinate {
            plot.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y))
        }
        let gestureStart = ProcessInfo.processInfo.systemUptime
        plot.pinch(withScale:1.45,velocity:1.5)
        location(0.3,0.4).press(forDuration:0.05,thenDragTo:location(0.55,0.4))
        location(0.45,0.45).press(forDuration:0.6)
        XCTAssertEqual(plot.value as? String,"Inspecting candle")
        print("UI elapsed pinch, pan and held crosshair",ProcessInfo.processInfo.systemUptime-gestureStart)
        capture("Crosshair")
        location(0.4,0.4).tap()
        app.more("Drawing favorites")
        trend.tap()
        location(0.25,0.45).tap()
        location(0.64,0.28).tap()
        let duplicate = app.buttons["Duplicate"]
        XCTAssertTrue(duplicate.waitForExistence(timeout:6))
        location(0.25,0.45).press(forDuration:0.05,thenDragTo:location(0.35,0.39))
        duplicate.tap()
        capture("Drawing")
        let probe = app.descendants(matching:.any)["chart.cadence"].firstMatch
        if probe.exists { print("UI elapsed cadence sample",probe.value as? String ?? "") }
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.buttons["chart.draw"].waitForExistence(timeout:10))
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
        app.buttons["Screener"].firstMatch.tap()
        capture("Screener")
        app.buttons["News"].firstMatch.tap()
        _ = app.staticTexts.matching(NSPredicate(format:"label BEGINSWITH 'Checked'")).firstMatch.waitForExistence(timeout:12)
        capture("News")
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
        let controls = app.descendants(matching:.any)["chart.more"].firstMatch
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
        let titleHeight = app.navigationBars["Tools"].frame.height
        capture("Tools")
        XCTAssertFalse(app.descendants(matching:.any)["chart.assistant"].firstMatch.exists)
        app.descendants(matching:.any)["Settings & API Keys"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout:10))
        XCTAssertEqual(app.navigationBars["Settings"].frame.height,titleHeight,accuracy:2)
        capture("Settings")
        XCTAssertFalse(app.buttons["Replay welcome"].exists)
        app.tabBars.buttons["Charts"].tap()
        app.more("Chart controls")
        XCTAssertTrue(app.navigationBars["Chart controls"].waitForExistence(timeout:8))
        capture("Controls")
    }

    @MainActor func testTimeframeResumeAndRelaunch() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchAuthorized()
        let menu = app.descendants(matching:.any)["chart.interval"].firstMatch
        func verify(_ period: String) {
            XCTAssertTrue(menu.waitForExistence(timeout:25))
            XCTAssertTrue(menu.label.contains(period) || (menu.value as? String) == period)
            XCTAssertFalse(app.buttons["intro.finish"].exists)
            XCTAssertFalse(app.secureTextFields["access.code"].exists)
        }
        func select(_ period: String) {
            menu.tap()
            let entry = app.descendants(matching:.any)["interval."+period].firstMatch
            if entry.waitForExistence(timeout:3) { entry.tap() } else { app.buttons[period].firstMatch.tap() }
            XCTAssertTrue(entry.waitForNonExistence(timeout:12))
            verify(period)
        }
        select("5m")
        app.tabBars.buttons["Watchlist"].tap()
        app.tabBars.buttons["Charts"].tap()
        verify("5m")
        app.backgroundForRelaunch()
        app.activate()
        verify("5m")
        select("15m")
        app.backgroundForRelaunch()
        app.terminate()
        app.launch()
        verify("15m")
        app.buttons["chart.symbol"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Symbols"].waitForExistence(timeout:12))
        capture("Symbols")
        app.buttons["Close"].firstMatch.tap()
        app.buttons["chart.draw"].tap()
        XCTAssertTrue(app.navigationBars["Drawings"].waitForExistence(timeout:10))
        capture("Drawings")
        app.buttons["Done"].firstMatch.tap()
        app.buttons["chart.indicators"].tap()
        XCTAssertTrue(app.navigationBars["Indicators"].waitForExistence(timeout:10))
        app.buttons["Done"].firstMatch.tap()
        select("1h")
    }

    @MainActor func testWorkspacePracticeAndSmart() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-drawing.favorites","Long Position|Fib Retracement","-patterns","YES"]
        app.launchAuthorized()
        _ = app.staticTexts["LIVE"].firstMatch.waitForExistence(timeout:10)
        app.buttons["chart.smart"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Smart analysis"].waitForExistence(timeout:12))
        let level = app.buttons["smart.level.0"].firstMatch
        _ = level.waitForExistence(timeout:6)
        capture("Analysis")
        app.buttons["Compare"].firstMatch.tap()
        _ = app.buttons["Open 1h chart"].firstMatch.waitForExistence(timeout:18)
        capture("Intervals")
        app.buttons["Done"].firstMatch.tap()
        app.openMore()
        capture("More")
        let replay = app.buttons["Replay practice"].firstMatch
        XCTAssertTrue(replay.waitForExistence(timeout:10))
        if !replay.isEnabled { throw XCTSkip("History unavailable") }
        replay.tap()
        let next = app.buttons["practice.next"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout:12))
        let value = app.staticTexts["practice.progress"].firstMatch
        let prior = value.label
        next.tap()
        XCTAssertNotEqual(value.label,prior)
        capture("Practice")
        app.buttons["Ledger"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Practice ledger"].waitForExistence(timeout:12))
        capture("Ledger")
        app.buttons["Done"].firstMatch.tap()
        app.buttons["End"].firstMatch.tap()
        XCTAssertTrue(app.buttons["chart.more"].firstMatch.waitForExistence(timeout:12))
        app.more("Drawing favorites")
        let long = app.buttons["quick.Long Position"].firstMatch
        XCTAssertTrue(long.waitForExistence(timeout:12))
        long.tap()
        let plot = app.descendants(matching:.any)["chart.plot"].firstMatch
        for p in [CGVector(dx:0.22,dy:0.32),CGVector(dx:0.50,dy:0.44),CGVector(dx:0.57,dy:0.12)] {
            plot.coordinate(withNormalizedOffset:p).tap()
        }
        let risk = app.buttons["drawing.risk"].firstMatch
        XCTAssertTrue(risk.waitForExistence(timeout:10))
        let ratio = app.buttons["drawing.ratio"].firstMatch
        XCTAssertTrue(ratio.waitForExistence(timeout:8))
        ratio.tap()
        let preset = app.buttons["ratio.1:2"].firstMatch
        XCTAssertTrue(preset.waitForExistence(timeout:8))
        preset.tap()
        let lock = app.switches["ratio.lock"].firstMatch
        XCTAssertTrue(lock.waitForExistence(timeout:8))
        XCTAssertEqual(lock.value as? String,"0")
        lock.tap()
        let enabled = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == '1'"),object:lock)
        XCTAssertEqual(XCTWaiter.wait(for:[enabled],timeout:5),.completed)
        capture("Ratio")
        let apply = app.buttons["ratio.apply"].firstMatch
        XCTAssertTrue(apply.isEnabled)
        apply.tap()
        XCTAssertTrue(ratio.waitForExistence(timeout:8))
        capture("Position")
        app.buttons["Close drawing controls"].firstMatch.tap()
        XCTAssertTrue(app.buttons["chart.draw"].firstMatch.waitForExistence(timeout:8))
        capture("LongRest")
        plot.coordinate(withNormalizedOffset:CGVector(dx:0.35,dy:0.23)).tap()
        XCTAssertTrue(ratio.waitForExistence(timeout:8))
        app.buttons["Duplicate"].firstMatch.tap()
        capture("Dense")
        risk.tap()
        XCTAssertTrue(app.navigationBars["Demo risk"].waitForExistence(timeout:10))
        capture("Sizing")
        app.buttons["Done"].firstMatch.tap()
    }

    @MainActor func testLightShortAndRotate() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication()
        app.launchArguments = ["-drawing.favorites","Short Position|Date and Price Range"]
        app.launchAuthorized()
        app.tabBars.buttons["Tools"].tap()
        app.descendants(matching:.any)["Settings & API Keys"].firstMatch.tap()
        let light = app.buttons["Liquid Light"].firstMatch
        XCTAssertTrue(light.waitForExistence(timeout:10))
        light.tap()
        app.tabBars.buttons["Charts"].tap()
        _ = app.staticTexts["LIVE"].waitForExistence(timeout:10)
        app.more("Drawing favorites")
        let short = app.buttons["quick.Short Position"].firstMatch
        XCTAssertTrue(short.waitForExistence(timeout:10))
        short.tap()
        let plot = app.descendants(matching:.any)["chart.plot"].firstMatch
        for p in [CGVector(dx:0.20,dy:0.32),CGVector(dx:0.55,dy:0.18),CGVector(dx:0.55,dy:0.59)] {
            plot.coordinate(withNormalizedOffset:p).tap()
        }
        XCTAssertTrue(app.buttons["drawing.ratio"].firstMatch.waitForExistence(timeout:10))
        capture("ShortLight")
        app.buttons["Close drawing controls"].firstMatch.tap()
        XCTAssertTrue(app.buttons["chart.draw"].firstMatch.waitForExistence(timeout:8))
        capture("ShortRest")
        plot.coordinate(withNormalizedOffset:CGVector(dx:0.36,dy:0.29)).tap()
        XCTAssertTrue(app.buttons["drawing.ratio"].firstMatch.waitForExistence(timeout:8))
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(plot.waitForExistence(timeout:8))
        capture("ShortWide")
        XCUIDevice.shared.orientation = .portrait
        // Leave the shared simulator chart exactly as it was for the range and pan journeys.
        let remove = app.buttons["Delete"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout:10))
        remove.tap()
        XCTAssertTrue(app.buttons["chart.draw"].firstMatch.waitForExistence(timeout:10))
        app.tabBars.buttons["Tools"].tap()
        if !app.buttons["Liquid Dark"].firstMatch.waitForExistence(timeout:3) {
            app.descendants(matching:.any)["Settings & API Keys"].firstMatch.tap()
        }
        app.buttons["Liquid Dark"].firstMatch.tap()
    }

    @MainActor private func capture(_ name: String) {
        let image = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
    }
}
extension XCUIApplication {
    @MainActor func openMore() {
        let menu = descendants(matching:.any)["chart.more"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout:15))
        let start = ProcessInfo.processInfo.systemUptime
        menu.tap()
        XCTAssertTrue(navigationBars["Chart tools"].waitForExistence(timeout:15))
        print("UI elapsed more to accessible sheet",ProcessInfo.processInfo.systemUptime-start)
    }
    @MainActor func more(_ label: String) {
        openMore()
        let entry = buttons[label].firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout:12))
        entry.tap()
        XCTAssertTrue(navigationBars["Chart tools"].waitForNonExistence(timeout:12))
    }
    @MainActor func submitInvite(_ code: String) {
        let field = secureTextFields["access.code"]
        XCTAssertTrue(field.waitForExistence(timeout:10))
        field.tap()
        // Wait for the secure keyboard before sending the simulator fixture.
        _ = keyboards.firstMatch.waitForExistence(timeout:4)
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
        if !tabBars.buttons["Markets"].waitForExistence(timeout:4) && secureTextFields["access.code"].waitForExistence(timeout:3) {
            submitInvite("Simulator Access")
        }
        XCTAssertTrue(tabBars.buttons["Markets"].waitForExistence(timeout:20))
    }
}
