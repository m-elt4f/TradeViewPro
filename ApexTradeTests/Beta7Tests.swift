import XCTest
@testable import ApexTrade

final class Beta7Tests: XCTestCase {
    @MainActor func testRestoreOrderedDisabledAndEmpty() throws {
        let key = UUID().uuidString
        let store = try XCTUnwrap(UserDefaults(suiteName:key))
        defer { store.removePersistentDomain(forName:key) }
        let app = AppEnvironment(automatic:false,indicatorDefaults:store)
        app.activeIndicators.reverse()
        app.activeIndicators[0].isEnabled = false
        app.activeIndicators[1].lineWidth = 3.25
        app.activeIndicators[1].colorHex = "#0000FF"
        app.activeIndicators[1].parameters["period"] = 7
        XCTAssertEqual(AppEnvironment(automatic:false,indicatorDefaults:store).activeIndicators,app.activeIndicators)
        app.activeIndicators.removeAll()
        XCTAssertTrue(AppEnvironment(automatic:false,indicatorDefaults:store).activeIndicators.isEmpty)
    }

    func testLeaseExpiryOfflineAndRollback() {
        let now = Date()
        let r = SessionVault.Receipt(token:String(repeating:"x",count:64),checked:now,until:now.addingTimeInterval(600))
        XCTAssertTrue(r.usable(now))
        XCTAssertFalse(r.usable(now.addingTimeInterval(300)))
        XCTAssertFalse(r.usable(now.addingTimeInterval(-1)))
        XCTAssertFalse(SessionVault.Receipt(token:r.token,checked:now,until:now).usable(now))
    }

    func testMetalIdentityAndTimestamps() throws {
        let snapshot = MetalFeed.Snapshot(symbol:"XAU",currency:"USD",updatedAt:"2026-01-01T00:00:00Z",price:23)
        let now = Date(timeIntervalSince1970:1800000000)
        XCTAssertEqual(try snapshot.point(SymbolCatalog.metals[0],now:now).close,23)
        XCTAssertThrowsError(try snapshot.point(SymbolCatalog.metals[1],now:now))
        XCTAssertThrowsError(try snapshot.point(SymbolCatalog.metals[0],now:.distantPast))
    }

    func testMarketIdentityAndObservationHygiene() throws {
        XCTAssertEqual(Set(SymbolCatalog.searchable.map(\.id)).count,SymbolCatalog.searchable.count)
        XCTAssertEqual(Set(SymbolCatalog.defaults.map(\.assetClass)),Set(AssetClass.allCases))
        XCTAssertEqual(SymbolCatalog.fx.first?.krakenResultKey,"ZEURZUSD")
        let yen = try XCTUnwrap(SymbolCatalog.fx.first { $0.ticker == "USD/JPY" })
        XCTAssertEqual(yen.quoteCurrency,"JPY")
        XCTAssertNil(yen.alternate)
        XCTAssertEqual(ChartPreference(SymbolCatalog.observations[0],.m5).timeframe,.d1)
        let values = DailyRates.parse([["NEW_DATE":"2026-01-02","BC_10YEAR":"4.1"],["NEW_DATE":"2026-01-03","BC_10YEAR":"NaN"],["NEW_DATE":"garbage","BC_10YEAR":"4.2"]])
        XCTAssertEqual(values["BC_10YEAR"]?.map(\.close),[4.1])
    }

    private let btc = SymbolCatalog.usd[0]
    private func price(_ value:Double,_ age:Double = 0) -> MarketQuote {
        MarketQuote(symbolID:btc.id,price:value,open:value,high:value,low:value,previousClose:value,volume:1,timestamp:Date().addingTimeInterval(-age),freshness:.realTime)
    }
    func testSpotLimitsAndStaleData() throws {
        var book = SpotBook()
        for quote in [nil,price(.nan),price(100,65),price(100).cached(),price(100,-40)] {
            XCTAssertThrowsError(try book.submit(btc,side:.buy,units:1,limit:nil,quote:quote))
        }
        try book.submit(btc,side:.buy,units:2,limit:90,quote:price(100))
        XCTAssertEqual(book.reserved(nil),180.18,accuracy:0.00001)
        book.observe(price(80,100))
        XCTAssertTrue(book.lots.isEmpty)
        book.observe(price(88))
        XCTAssertEqual(try XCTUnwrap(book.lots[btc.id]).average,90.09,accuracy:0.00001)
        try book.submit(btc,side:.sell,units:2,limit:105,quote:price(100))
        XCTAssertThrowsError(try book.submit(btc,side:.sell,units:1,limit:nil,quote:price(100)))
        book.observe(price(110))
        XCTAssertTrue(book.lots.isEmpty)
        XCTAssertEqual(book.realized,29.61,accuracy:0.00001)
        XCTAssertEqual(book.cash,100029.61,accuracy:0.00001)
        XCTAssertEqual(book.history.count,2)
    }
    func testFuturesIsolationFundingLiquidationAndMigration() throws {
        var account = PaperTradingEngine(account:PaperAccount())
        _ = try account.placeOrder(symbol:btc,side:.sell,type:.market,quantity:2,currentMarketPrice:100,leverage:10,fundingBps:1)
        let position = try XCTUnwrap(account.positions.first)
        XCTAssertEqual(position.margin,20)
        XCTAssertEqual(position.funding(at:position.openedAt.addingTimeInterval(28801)),-0.02,accuracy:1e-6)
        XCTAssertEqual(position.liquidation(),110/1.005,accuracy:1e-6)
        XCTAssertEqual(account.processPriceTick(symbolID:btc.id,price:190).first?.exitReason,"Isolated liquidation")
        XCTAssertEqual(account.account.cashBalance,99980)
        XCTAssertEqual(account.spot.cash,100000)
        _ = try account.placeOrder(symbol:btc,side:.buy,type:.market,quantity:1,currentMarketPrice:100)
        account.positions[0].leverage = nil
        let restored = try JSONDecoder().decode(PaperTradingEngine.self,from:JSONEncoder().encode(account))
        XCTAssertEqual(restored.positions.first?.margin,100)
        XCTAssertEqual(restored.closedTrades.count,1)
        XCTAssertNil(restored.spotBook)
    }

    func testScriptMarkersAndLimits() throws {
        let bars = [3.0,2,1,4,1].enumerated().map { i,v in
            Candle(timestamp:Date(timeIntervalSince1970:Double(i)*60),open:v,high:v+1,low:v-0.5,close:v,volume:1)
        }
        var item = IndicatorConfig(type:.custom)
        item.script = ChartScript.example
        item.parameters = ["FAST":1,"SLOW":2]
        item.overlay = true
        let out = try ChartScript.run(item,on:bars).output
        XCTAssertTrue(out.isOverlay)
        XCTAssertEqual(out.series["BUY"]?.map(\.time),[180])
        XCTAssertEqual(out.series["SELL"]?.map(\.value),[2])
        item.script = "plot C LAG1 C + 2 /\nbuy C O >= V 0 > AND"
        XCTAssertEqual(try ChartScript.run(item,on:bars).output.series["line1"]?.first?.value,2.5)
        for invalid in ["loop","plot C SMA999","sell file","plot C +","input n 0","plot C\nplot bogus",String(repeating:"plot C\n",count:1000)] {
            item.script = invalid
            XCTAssertThrowsError(try ChartScript.run(item,on:bars)) { XCTAssertTrue($0.localizedDescription.contains("Line")) }
        }
    }
}
