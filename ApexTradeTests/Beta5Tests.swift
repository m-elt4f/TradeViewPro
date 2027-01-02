import XCTest
import CryptoKit
@testable import ApexTrade

final class Beta5Tests: XCTestCase {
    func testSignedOrigin() throws {
        let key = P256.Signing.PrivateKey()
        let publicKey = key.publicKey.derRepresentation.base64EncodedString()
        let url = "https://trade-world-access.test.workers.dev"
        let signature = try key.signature(for:Data(url.utf8)).rawRepresentation.base64EncodedString()
        let record = AccessOrigin(origin:url,signature:signature)
        XCTAssertEqual(try record.verified(key:publicKey),url)
        XCTAssertThrowsError(try record.verified())
        XCTAssertThrowsError(try AccessOrigin(origin:url+"x",signature:signature).verified(key:publicKey))
    }
    func testCommandAndScreenLabels() {
        let s = SymbolCatalog.usd[1]
        for prompt in ["Analyze Bitcoin","بیت کوین را تحلیل کن","BTC-USD 1h"] {
            XCTAssertEqual(ChartRequest.command(prompt,selected:s,tf:.h1)?.symbol.base,"BTC")
        }
        XCTAssertNil(ChartRequest.command("Hello",selected:s,tf:.h1))
        XCTAssertNil(ChartRequest.command("Analyze Bitcoin and send money",selected:s,tf:.h1))
        let scan = ChartScan.parse(["BTC-USD · COINBASE","1h"],axis:["123.44","volume"])
        XCTAssertEqual(scan.symbol?.base,"BTC")
        XCTAssertEqual(scan.period,.h1)
        XCTAssertEqual(scan.labels,["123.44"])
        XCTAssertNil(ChartScan.parse(["ETH-USD BTC-USD"],axis:[]).symbol)
        XCTAssertNil(ChartScan.parse(["BINANCE BTCUSDT 1h"],axis:[]).symbol)
        XCTAssertNil(ChartScan.parse(["COINBASE BTC-USD 1M 1m"],axis:[]).period)
        XCTAssertNil(ChartScan.parse(["Unreadable"],axis:[]).period)
    }
    func testClosedBarsAndOldData() {
        let now = Date(timeIntervalSince1970:36000)
        let candles = (0..<100).map { i -> Candle in
            let p = Double(i+10)
            return Candle(timestamp:now.addingTimeInterval(Double(i-100)*60),open:p,high:p+2,low:p-1,close:p+1,volume:3)
        }
        func report(_ rows: [Candle],_ time: Date) -> String {
            ChartResearch.report(symbol:SymbolCatalog.usd[0],tf:.m1,rows:rows,english:true,now:time)
        }
        XCTAssertTrue(report(candles,now).contains("Uptrend"))
        XCTAssertTrue(report(candles,now).contains("Scenarios"))
        XCTAssertTrue(report(candles,now.addingTimeInterval(7200)).contains("Stale"))
        XCTAssertTrue(report([],now).contains("Insufficient"))
    }
    func testFreePlacement() {
        let p = AssistantPlacement(size:CGSize(width:424,height:510))
        let point = CGPoint(x:197,y:331)
        let ratio = p.fraction(point)
        XCTAssertEqual(p.point(Double(ratio.x),Double(ratio.y)).x,197,accuracy:0.001)
        XCTAssertEqual(p.point(Double(ratio.x),Double(ratio.y)).y,331,accuracy:0.001)
        XCTAssertEqual(p.clamp(CGPoint(x:429,y:0)),CGPoint(x:400,y:24))
        XCTAssertEqual(p.clamp(CGPoint(x:1,y:900)),CGPoint(x:24,y:486))
    }
}
