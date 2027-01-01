import XCTest
@testable import ApexTrade

final class ChartTransformationsTests: XCTestCase {

    func testHeikinAshi() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let candles = [
            Candle(timestamp: start, open: 100, high: 110, low: 95, close: 105, volume: 100),
            Candle(timestamp: start.addingTimeInterval(60), open: 105, high: 115, low: 100, close: 112, volume: 120)
        ]
        let ha = ChartTransformations.heikinAshi(candles)
        XCTAssertEqual(ha.count, 2)
        XCTAssertEqual(ha[0].close, 102.5, accuracy: 1e-9)
        XCTAssertEqual(ha[0].open, 102.5, accuracy: 1e-9)
        XCTAssertEqual(ha[1].open, 102.5, accuracy: 1e-9)
    }

    func testRenkoGeneratesBricks() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let prices = [100.0, 102.0, 105.0, 108.0, 111.0, 106.0, 102.0]
        let candles = prices.enumerated().map { idx, p in
            Candle(timestamp: start.addingTimeInterval(Double(idx) * 60), open: p, high: p + 0.5, low: p - 0.5, close: p, volume: 50)
        }
        let bricks = ChartTransformations.renko(candles, brickSize: 2.0)
        XCTAssertGreaterThanOrEqual(bricks.count, 5)
    }

    func testTimeframeAggregation() {
        let start = Date(timeIntervalSince1970: 0)
        let m15: [Candle] = (0..<6).map { index -> Candle in
            let offset = Double(index)
            let timestamp = start.addingTimeInterval(offset * 900.0)
            return Candle(timestamp:timestamp,open:10.0+offset,high:12.0+offset,
                          low:9.0+offset,close:11.0+offset,volume:100)
        }
        let m45 = ChartTransformations.aggregate(m15, targetIntervalSeconds: 2700)
        XCTAssertEqual(m45.count, 2)
        XCTAssertEqual(m45[0].volume, 300, accuracy: 1e-9)
    }
}
