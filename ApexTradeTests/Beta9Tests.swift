import XCTest
@testable import ApexTrade

private actor ReadingFeed:MarketDataProvider {
    let providerID:DataProviderID = .coinbase
    let freshness:DataFreshness = .snapshot
    private(set) var calls = 0
    func fetchQuote(symbol:MarketSymbol) async throws -> MarketQuote { throw NetworkError.noData }
    func fetchCandles(symbol:MarketSymbol,timeframe:Timeframe,limit:Int) async throws -> [Candle] {
        calls += 1
        return bars(timeframe)
    }
}

private func bars(_ tf:Timeframe) -> [Candle] {
    let end = History.bucket(Date(),tf)
    return (0..<100).map { i in
        let p = Double(100+i)
        return Candle(timestamp:end.addingTimeInterval(Double(i-100)*tf.seconds),open:p,high:p+3,low:p-1,close:p+1,volume:30)
    }
}

final class Beta9Tests:XCTestCase {
    func testLabelDensity() throws {
        for bounds in [CGRect(x:0,y:0,width:346,height:510),CGRect(x:0,y:0,width:790,height:145)] {
            let labels = ChartLabels()
            labels.reserve(CGRect(x:0,y:0,width:bounds.width,height:54))
            for _ in 0..<50 {
                _ = labels.place(CGPoint(x:bounds.midX,y:bounds.midY),size:CGSize(width:121,height:22),in:bounds)
            }
            XCTAssertGreaterThan(labels.used.count,3)
            for (i,r) in labels.used.enumerated() {
                XCTAssertTrue(bounds.contains(r))
                XCTAssertFalse(labels.used.dropFirst(i+1).contains { r.intersects($0) })
            }
        }
    }
    func testWicksAndFreePlacement() throws {
        let rows = bars(.m15)
        var frame = ChartFrame(rows,Viewport(),CGSize(width:440,height:600),"Log",oscillator:true)
        let c = rows[78],p = CGPoint(x:frame.x(78),y:frame.y(rows[78].high))
        let pair = try XCTUnwrap(frame.candleRange(at:p,tool:.datePrice,tf:.m15,full:true))
        XCTAssertEqual(pair.map(\.price),[c.low,c.high])
        XCTAssertEqual(pair[0].time,c.timestamp.timeIntervalSince1970)
        XCTAssertEqual(pair[1].time-pair[0].time,900)
        XCTAssertNil(frame.candleRange(at:p,tool:.trendLine,tf:.m15))
        XCTAssertNil(frame.candleRange(at:.zero,tool:.datePrice,tf:.m15))
        frame.synthetic = true
        XCTAssertNil(frame.candleRange(at:p,tool:.priceRange,tf:.m15))
    }
    func testPositionGeometryAndFees() throws {
        func plan(_ long:Bool,_ stop:Double,_ target:Double) -> PositionPlan? {
            PositionPlan(DrawingObject(symbolID:"test",type:long ? .longPosition:.shortPosition,anchors:[100,stop,target].map {
                DrawingAnchor(time:0,price:$0,normalizedX:0,normalizedY:0)
            }))
        }
        XCTAssertNil(plan(true,105,90))
        XCTAssertNil(plan(false,100,90))
        for p in [try XCTUnwrap(plan(true,95,110)),try XCTUnwrap(plan(false,105,90))] {
            XCTAssertEqual(p.ratio,2)
            let result = try XCTUnwrap(p.size(cash:10000,percent:1,leverage:2,bps:10))
            XCTAssertEqual(result.loss,100,accuracy:1e-7)
            XCTAssertLessThan(result.size,20)
            XCTAssertGreaterThan(result.gain,result.loss)
            XCTAssertNil(p.size(cash:10000,percent:1,leverage:20,bps:10))
            XCTAssertNil(p.size(cash:10000,percent:0,leverage:1,bps:0))
        }
    }
    func testFutureIsolationAndAmbiguity() throws {
        let rows = bars(.m15)
        let snapshot = PracticeSession(symbol:SymbolCatalog.usd[0],tf:.m15,rows:rows,configs:[])
        let first = snapshot.revealed(65)
        XCTAssertEqual(first.last,rows[64])
        let cutoff = rows[65].timestamp
        let visible = ChartResearch.reading(symbol:snapshot.symbol,tf:.m15,rows:first,english:true,now:cutoff)
        let hidden = ChartResearch.reading(symbol:snapshot.symbol,tf:.m15,rows:rows,english:true,now:cutoff)
        XCTAssertEqual(visible.text,hidden.text)
        XCTAssertEqual(visible.levels,[143,166])
        var ledger = PracticeBook()
        ledger.queue(.init(long:true,quantity:2,stop:163,target:168),after:rows[64])
        ledger.advance(rows[64])
        XCTAssertNil(ledger.position)
        ledger.advance(Candle(timestamp:cutoff,open:165,high:171,low:161,close:166,volume:1))
        XCTAssertEqual(ledger.history.first?.reason,"Stop")
        XCTAssertEqual(ledger.balance,9995.344,accuracy:1e-7)
    }
    func testShortGap() {
        let rows = bars(.h1)
        var book = PracticeBook()
        book.queue(.init(long:false,quantity:1,stop:109,target:90),after:rows[0])
        book.advance(rows[1])
        book.advance(Candle(timestamp:rows[2].timestamp,open:114,high:116,low:88,close:91,volume:1))
        XCTAssertEqual(book.history.first?.exit,114)
        XCTAssertEqual(book.history.first?.reason,"Stop gap")
    }
    func testComparisonAndCache() async {
        let feed = ReadingFeed()
        let store = LocalStore(namespace:UUID().uuidString)
        let desk = IntervalDesk(market:MarketDataManager(overrides:[.coinbase:feed],store:store))
        var values = [ChartReading]()
        for tf in [Timeframe.m15,.h1,.h4,.h1] {
            let value = await desk.read(SymbolCatalog.usd[0],tf)
            XCTAssertEqual(value.trend,"Uptrend")
            values.append(value)
        }
        let calls = await feed.calls
        XCTAssertEqual(calls,3)
        XCTAssertTrue(IntervalDesk.agreement(values).contains("agree"))
        values[0].trend = "Downtrend"
        XCTAssertTrue(IntervalDesk.agreement(values).contains("Mixed"))
        await store.clearCache()
    }
    func testDariAndIncremental() throws {
        var data = bars(.h1)
        let fa = ChartResearch.report(symbol:SymbolCatalog.usd[0],tf:.h1,rows:data,english:false)
        for text in ["روند:","حمایت و مقاومت","٫","؛","صعودی","نزولی","نتیجه:"] { XCTAssertTrue(fa.contains(text)) }
        let config = IndicatorConfig(type:.ema)
        let output = TechnicalIndicators.compute(config:config,candles:data)
        let old = data.removeLast()
        data.append(Candle(timestamp:old.timestamp,open:199,high:210,low:197,close:208,volume:20))
        let updated = try XCTUnwrap(TechnicalIndicators.reviseEMA(config,rows:data,prior:output))
        XCTAssertEqual(updated.series["main"]?.last?.value,TechnicalIndicators.compute(config:config,candles:data).series["main"]?.last?.value)
    }
}
