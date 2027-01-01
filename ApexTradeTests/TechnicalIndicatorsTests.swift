import XCTest
@testable import ApexTrade

final class TechnicalIndicatorsTests: XCTestCase {

    private func makeCandles(count: Int = 120) -> [Candle] {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        return (0..<count).map { i in
            let base = 100.0 + Double(i) * 0.5 + sin(Double(i) * 0.25) * 4.0
            let open = base - 0.6
            let close = base + (i % 2 == 0 ? 0.9 : -0.7)
            let high = max(open, close) + 1.2
            let low = min(open, close) - 1.1
            return Candle(
                timestamp: start.addingTimeInterval(Double(i) * 3600),
                open: open, high: high, low: low, close: close,
                volume: 1000.0 + Double(i % 7) * 250.0
            )
        }
    }

    func testSMA() {
        let values = [1.0, 2.0, 3.0, 4.0, 5.0]
        let out = TechnicalIndicators.sma(values, period: 3)
        XCTAssertNil(out[0])
        XCTAssertNil(out[1])
        XCTAssertEqual(out[2]!, 2.0, accuracy: 1e-9)
        XCTAssertEqual(out[3]!, 3.0, accuracy: 1e-9)
        XCTAssertEqual(out[4]!, 4.0, accuracy: 1e-9)
    }

    func testEMAAndWMA() {
        let values = (1...30).map(Double.init)
        let emaOut = TechnicalIndicators.ema(values, period: 10)
        let wmaOut = TechnicalIndicators.wma(values, period: 10)
        XCTAssertNotNil(emaOut.last ?? nil)
        XCTAssertNotNil(wmaOut.last ?? nil)
        XCTAssertGreaterThan(wmaOut.last!!, emaOut[9]!)
    }

    func testRSIInBounds() {
        let candles = makeCandles()
        let rsi = TechnicalIndicators.rsi(candles.map(\.close), period: 14).compactMap { $0 }
        XCTAssertFalse(rsi.isEmpty)
        for v in rsi {
            XCTAssertGreaterThanOrEqual(v, 0.0)
            XCTAssertLessThanOrEqual(v, 100.0)
        }
    }

    func testAll21IndicatorsComputeWithoutCrashing() {
        let candles = makeCandles(count: 140)
        for type in IndicatorType.allCases {
            let cfg = IndicatorConfig(type: type)
            let output = TechnicalIndicators.compute(config: cfg, candles: candles)
            XCTAssertEqual(output.type, type)
            let hasAnyData = !output.series.values.flatMap({ $0 }).isEmpty
                || !output.horizontalLevels.isEmpty
                || !output.volumeBins.isEmpty
            XCTAssertTrue(hasAnyData, "Expected non-empty output for \(type.rawValue)")
        }
    }

    func testFibonacciAndPivotLevels() {
        let candles = makeCandles(count: 80)
        let fibs = TechnicalIndicators.fibonacciLevels(candles, lookback: 60)
        let pivots = TechnicalIndicators.pivotPoints(candles)
        XCTAssertEqual(fibs.count, 7)
        XCTAssertEqual(pivots.count, 7)
    }
}
