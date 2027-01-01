import XCTest
@testable import ApexTrade

final class IntegrationTests: XCTestCase {
    private func bars(_ count: Int) -> [Candle] {
        (0..<count).map { i in
            let price = 100.0 + Double(i % 43)
            return Candle(timestamp:Date(timeIntervalSince1970:Double(i)*60),open:price,high:price+1,low:price-1,close:price,volume:10)
        }
    }
    func testVenueParsingAndDedup() throws {
        let input = Data("[[60,9,12,10,11,3],[0,9,12,10,10,4],[60,8,12,10,9,5],[120,12,10,9,10,5]]".utf8)
        let parsed = try CoinbaseProvider.decode(input)
        XCTAssertEqual(parsed.map(\.close),[10,9])
        let data = Data(#"{"type":"match","product_id":"BTC-USD","trade_id":23,"time":"2025-01-01T15:01:02.223Z","price":"101","size":"0.6","side":"sell"}"#.utf8)
        let trade = try XCTUnwrap(TradePrint.decode(data,provider:.coinbase).first?.1)
        XCTAssertTrue(trade.buy)
        XCTAssertEqual(trade.id,23)
        XCTAssertEqual(trade.size,0.6)
        XCTAssertTrue(TradePrint.decode(data,provider:.kraken).first?.1.buy == false)
    }
    func testTicksRollAndRejectOlderBuckets() {
        var series = bars(1)
        for second in [40,60,85,20] {
            History.apply(TradePrint(id:Int64(second),time:Date(timeIntervalSince1970:Double(second)),price:99,size:2,buy:false),to:&series,timeframe:.m1)
        }
        XCTAssertEqual(series.map(\.volume),[12,4])
        XCTAssertEqual(series.last?.timestamp.timeIntervalSince1970,60)
        XCTAssertEqual(WebSocketClient.retryDelay(0),1)
        XCTAssertEqual(WebSocketClient.retryDelay(50),60)
    }
    func testOfflineStore() async throws {
        let store = LocalStore(namespace:"Test-\(UUID().uuidString)")
        let source = bars(300)
        try await store.save(source,key:"BTC/USD",isCache:true)
        let cached = await store.load([Candle].self,key:"BTC/USD",isCache:true)
        XCTAssertEqual(cached,source)
        await store.clearCache()
    }
    func testFormulaAndNextOpen() throws {
        let data = bars(6)
        let values = try Formula.evaluate("C SMA2 EMA2",on:data)
        XCTAssertEqual(values[2],101)
        XCTAssertThrowsError(try Formula.evaluate("C SMA0",on:data))
        XCTAssertThrowsError(try Formula.evaluate("C +",on:data))
        let report = try Backtest.run(data,signal:"C 100 >",balance:1020,fees:0,slip:0,allocation:100)
        XCTAssertEqual(report.profits,[30])
        XCTAssertEqual(report.winRate,100)
        let net = try Backtest.run(data,signal:"C 100 >",balance:1020,fees:10,slip:10,allocation:100)
        XCTAssertLessThan(net.profits[0],30)
    }
    func testPaperCosts() throws {
        var paper = PaperTradingEngine(account:PaperAccount(feeBps:10,slippageBps:10))
        let btc = SymbolCatalog.defaults[9]
        _ = try paper.placeOrder(symbol:btc,side:.buy,type:.market,quantity:1,currentMarketPrice:100)
        let result = try paper.closePosition(id:paper.positions[0].id,at:100)
        XCTAssertEqual(result.realizedPnL,-0.4,accuracy:1e-8)
        XCTAssertEqual(paper.account.cashBalance,99999.6,accuracy:1e-7)
    }
    func testVolumeAndBook() async {
        let data = bars(100)
        let profile = Profile(data)
        XCTAssertEqual(profile.rows.map(\.volume).reduce(0,+),1000,accuracy:1e-6)
        let area = profile.rows[profile.lower...profile.upper].map(\.volume).reduce(0,+)
        XCTAssertGreaterThanOrEqual(area,700)
        let book = Book()
        await book.consume(Data(#"{"bids":[["100","2"]],"asks":[["101","3"]]}"#.utf8))
        await book.consume(Data(#"{"changes":[["sell","101","0"],["buy","100","5"]]}"#.utf8))
        let levels = await book.levels()
        XCTAssertEqual(levels.count,1)
        XCTAssertEqual(levels.first?.buy,5)
    }

    func testSignalsAndScans() {
        XCTAssertTrue(MarketMetrics.matches("Alert me when price is above 10",["PRICE":11]))
        XCTAssertFalse(MarketMetrics.matches("PRICE > 5 AND RSI < 20",["PRICE":11]))
        XCTAssertTrue(MarketMetrics.matches("PRICE > RESISTANCE OR RSI < 20",["PRICE":11,"RESISTANCE":10]))
        let data = bars(42)
        let results = PatternEngine.detect(data)
        XCTAssertEqual(results.first(where:{$0.title == "Resistance"})?.price,141)
        let series = [IndicatorSeriesPoint(time:1,value:23), IndicatorSeriesPoint(time:2,value:31)]
        XCTAssertTrue(AlertEngine.crosses(series,threshold:30,above:true))
        XCTAssertFalse(AlertEngine.crosses(series,threshold:22,above:true))
        let quote = MarketQuote(symbolID:"A",price:100,open:90,high:110,low:80,previousClose:95,volume:10,timestamp:Date(),freshness:.cached)
        XCTAssertNil(AlertEngine.evaluate(rule:PriceAlertRule(symbolID:"A",symbolTicker:"A",condition:.priceAbove,threshold:10),quote:quote))
    }
    func testFiftyStudies() {
        let data = bars(250)
        let types = IndicatorType.allCases
        let studies = (0..<50).map { TechnicalIndicators.compute(config:IndicatorConfig(type:types[$0 % types.count]),candles:data) }
        XCTAssertEqual(Set(studies.map(\.configID)).count,50)
        XCTAssertTrue(studies.flatMap { $0.series.values.flatMap { $0 } }.allSatisfy { $0.value.isFinite })
    }

    func testFortyThousandViewport() {
        let data = bars(40_000)
        for scale in ["Log","Linear","Percent"] {
            let frame = ChartFrame(data,Viewport(),CGSize(width:420,height:560),scale,oscillator:true)
            XCTAssertEqual(frame.rows.count,68)
            XCTAssertEqual(frame.price(frame.y(102)),102,accuracy:1e-8)
            XCTAssertEqual(frame.index(data.last!.timestamp.timeIntervalSince1970),39999)
        }
        measure(metrics:[XCTClockMetric(), XCTMemoryMetric()]) {
            _ = TechnicalIndicators.ema(data.map(\.close),period:40)
        }
    }
}
