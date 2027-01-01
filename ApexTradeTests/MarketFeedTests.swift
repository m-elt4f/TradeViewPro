import XCTest
import UIKit
@testable import ApexTrade

private struct TestFeed: MarketDataProvider {
    let providerID: DataProviderID
    var freshness: DataFreshness { .realTime }
    let result: [Candle]?
    func fetchCandles(symbol: MarketSymbol,timeframe: Timeframe,limit: Int) async throws -> [Candle] {
        guard let result else { throw NetworkError.httpStatus(451,"Unavailable") }
        return result
    }
    func fetchQuote(symbol: MarketSymbol) async throws -> MarketQuote { throw NetworkError.noData }
}

final class MarketFeedTests: XCTestCase {
    func testMarketMapAndMigration() throws {
        XCTAssertEqual(SymbolCatalog.crypto.count,51)
        XCTAssertEqual(Set(SymbolCatalog.crypto.map(\.id)).count,51)
        XCTAssertEqual(SymbolCatalog.usd.count,17)
        XCTAssertEqual(SymbolCatalog.usdt.count,9)
        for s in SymbolCatalog.crypto {
            XCTAssertEqual(SymbolCatalog.symbol(forID:s.id),s)
            if s.providerSymbol == "BNB/USDT" { XCTAssertNil(s.alternate); continue }
            let alternate = try XCTUnwrap(s.alternate)
            XCTAssertEqual(alternate.alternate,s)
            XCTAssertEqual(alternate.quoteCurrency,s.quoteCurrency)
            XCTAssertEqual(alternate.base,s.base)
            XCTAssertNotEqual(alternate.provider,s.provider)
        }
        let id = "Binance:BINANCE:BTCUSDT"
        let migrated = try XCTUnwrap(SymbolCatalog.symbol(forID:id))
        XCTAssertEqual(migrated.providerSymbol,"BTC/USDT")
        XCTAssertEqual(migrated.krakenPair,"XBTUSDT")
        XCTAssertEqual(SymbolCatalog.migrated([id,migrated.id]),[migrated.id])
        XCTAssertEqual(SymbolCatalog.usd.first { $0.base == "DOGE" }?.alternate?.krakenPair,"XDGUSD")
    }

    @MainActor func testDistinctBundledArtwork() throws {
        var logos = Set<Data>()
        for market in SymbolCatalog.usd {
            let png = try XCTUnwrap(UIImage(named:"Token"+market.base)?.pngData())
            XCTAssertTrue(logos.insert(png).inserted, market.base)
        }
    }

    func testFallbackPrefersNetworkOverCacheAndIsolatesSeries() async throws {
        let store = LocalStore(namespace:"Feeds-" + UUID().uuidString)
        let symbol = SymbolCatalog.usd[0]
        let alt = try XCTUnwrap(symbol.alternate)
        let candle = Candle(timestamp:Date(timeIntervalSince1970:60),open:2,high:3,low:1,close:2,volume:4)
        let other = Candle(timestamp:Date(timeIntervalSince1970:120),open:4,high:5,low:1,close:3,volume:5)
        try await store.save([candle],key:"ohlc_v2_" + symbol.id + "_1m",isCache:true)
        let manager = MarketDataManager(overrides:[
            .coinbase:TestFeed(providerID:.coinbase,result:nil),
            .kraken:TestFeed(providerID:.kraken,result:[other])],store:store)
        let result = try await manager.fetchCandles(symbol:symbol,timeframe:.m1)
        XCTAssertEqual(result.symbol,alt)
        XCTAssertEqual(result.candles,[other])
        let pinned = try await manager.fetchCandles(symbol:symbol,timeframe:.m1,fallback:false)
        XCTAssertEqual(pinned.freshness,.cached)
        XCTAssertEqual(pinned.candles,[candle])
        let offline = MarketDataManager(overrides:[
            .coinbase:TestFeed(providerID:.coinbase,result:[]),
            .kraken:TestFeed(providerID:.kraken,result:nil)],store:store)
        let cached = try await offline.fetchCandles(symbol:symbol,timeframe:.m1)
        XCTAssertEqual(cached.freshness,.cached)
        XCTAssertEqual(cached.symbol,symbol)
        await store.clearCache()
    }

    func testSnapshotsAndFreshness() throws {
        let now = Date()
        let cb = Data(#"{"BTC-USD":{"stats_24hour":{"last":"105","volume":"11","open":"100","high":"109","low":"99"}},"ETH-USD":{"stats_24hour":{"last":"NaN","high":"2","low":"1","volume":"8","open":"1"}}}"#.utf8)
        let kr = Data(#"{"error":[],"result":{"XXBTZUSD":{"c":["103","0.4"],"o":"99","h":["110","112"],"l":["96","94"],"v":["14","18"]}}}"#.utf8)
        let rates = try QuoteSnapshots.parse(cb,venue:.coinbase,now:now.addingTimeInterval(-80))
        XCTAssertEqual(rates.count,1)
        let other = try QuoteSnapshots.parse(kr,venue:.kraken,now:now)
        let symbol = SymbolCatalog.usd[0]
        var board = QuoteBoard()
        var partial = QuoteBoard()
        partial.merge([symbol.id:TradePrint(id:1,time:now,price:105,size:0.1,buy:true)])
        XCTAssertEqual(partial.pricesOnly(connected:[.coinbase],now:now)[symbol.id],105)
        XCTAssertTrue(partial.values(connected:[.coinbase],now:now).isEmpty)
        XCTAssertTrue(partial.pricesOnly(connected:[.coinbase],now:now.addingTimeInterval(65)).isEmpty)
        board.seed(rates+other)
        let pending = board.values(connected:[],now:now)
        let backup = try XCTUnwrap(QuoteBoard.display(symbol,quotes:pending))
        XCTAssertEqual(backup.price,103)
        XCTAssertEqual(backup.volume,14)
        XCTAssertEqual(backup.symbolID,symbol.alternate?.id)
        XCTAssertEqual(backup.freshness,.snapshot)
        XCTAssertNil(QuoteBoard.display(SymbolCatalog.usdt[0],quotes:pending))
        board.merge([symbol.id:TradePrint(id:4,time:now,price:106,size:0.1,buy:true)])
        let live = board.values(connected:[.coinbase],now:now)
        XCTAssertEqual(live[symbol.id]?.freshness,.realTime)
        XCTAssertEqual(live[symbol.id]?.price,106)
        XCTAssertEqual(live[symbol.id]?.changePercent,6)
        let afterLoss = board.values(connected:[],now:now)
        XCTAssertEqual(afterLoss[symbol.id]?.freshness,.cached)
        XCTAssertEqual(afterLoss[symbol.id]?.price,106)
        let backupID = try XCTUnwrap(symbol.alternate?.id)
        board.seed(try QuoteSnapshots.parse(cb,venue:.coinbase,now:now))
        board.merge([backupID:TradePrint(id:8,time:now,price:107,size:0.01,buy:true)])
        let wsFallback = board.values(connected:[.kraken],now:now)
        XCTAssertEqual(QuoteBoard.display(symbol,quotes:wsFallback,connected:[.kraken])?.symbolID,backupID)
        XCTAssertEqual(QuoteBoard.display(symbol,quotes:wsFallback,connected:[.coinbase,.kraken])?.symbolID,symbol.id)
        XCTAssertThrowsError(try QuoteSnapshots.parse(Data(#"{"error":["bad pair"]}"#.utf8),venue:.kraken,now:now))
    }

    func testHistoryAndLiveRollOverEveryTimeframe() throws {
        let start = try XCTUnwrap(TradePrint.date("2024-01-01T00:00:00Z")) // Monday, UTC
        let monthEnd = try XCTUnwrap(TradePrint.date("2024-02-01T00:00:00Z"))
        XCTAssertEqual(Timeframe.allCases.count,13)
        for tf in Timeframe.allCases {
            let next = tf == .M1 ? monthEnd : start.addingTimeInterval(tf.seconds)
            let first = Candle(timestamp:start,open:10,high:12,low:9,close:11,volume:3)
            let second = Candle(timestamp:next.addingTimeInterval(-0.5),open:11,high:14,low:10,close:13,volume:2)
            var data = History.aggregate([first,second],tf)
            XCTAssertEqual(data,[Candle(timestamp:start,open:10,high:14,low:9,close:13,volume:5)],tf.rawValue)
            History.apply(TradePrint(id:1,time:next.addingTimeInterval(-0.1),price:8,size:4,buy:false),to:&data,timeframe:tf)
            History.apply(TradePrint(id:2,time:next,price:12,size:1,buy:true),to:&data,timeframe:tf)
            XCTAssertEqual(data.map(\.timestamp),[start,next],tf.rawValue)
            XCTAssertEqual(data.map(\.volume),[9,1])
            XCTAssertEqual(data.map(\.low),[8,12])
            XCTAssertEqual(data.map(\.close),[8,12])
        }
        let leap = try XCTUnwrap(TradePrint.date("2024-02-29T23:59:59Z"))
        XCTAssertEqual(History.bucket(leap,.M1),monthEnd)
    }

    func testKrakenBatchedTradesAndReconnectReplay() throws {
        let msg = Data(#"{"channel":"trade","type":"update","data":[{"symbol":"BTC/USD","side":"buy","price":123.5,"qty":0.01,"trade_id":2,"timestamp":"2025-02-01T00:00:00.223456Z"},{"symbol":"BTC/USD","side":"sell","price":124,"qty":1,"trade_id":3,"timestamp":"2025-02-01T00:00:03.000000Z"}]}"#.utf8)
        let ticks = TradePrint.decode(msg,provider:.kraken).map { $0.1 }
        XCTAssertEqual(ticks.count,2)
        var cursor = TradeCursor()
        XCTAssertEqual((ticks+ticks).filter { cursor.accept($0) }.count,2)
        XCTAssertEqual(History.seconds(ticks+ticks).map(\.volume),[0.01,1])
        XCTAssertTrue(WebSocketClient.rejected(Data(#"{"success":false}"#.utf8)))
        XCTAssertTrue(WebSocketClient.rejected(Data(#"{"type":"error"}"#.utf8)))
        XCTAssertFalse(WebSocketClient.rejected(msg))
        XCTAssertEqual((0...7).map(WebSocketClient.retryDelay),[1,2,4,8,16,32,60,60])
    }
}
