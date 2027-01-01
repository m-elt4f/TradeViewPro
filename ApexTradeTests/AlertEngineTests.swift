import XCTest
@testable import ApexTrade

final class AlertEngineTests: XCTestCase {

    func testPriceAboveAlertTriggers() {
        let rule = PriceAlertRule(symbolID: "BTC", symbolTicker: "BTCUSDT", condition: .priceAbove, threshold: 50_000)
        let quote = MarketQuote(symbolID: "BTC", price: 50_500, open: 49_000, high: 51_000, low: 48_500, previousClose: 49_000, volume: 1000, timestamp: Date(), freshness: .realTime)
        let event = AlertEngine.evaluate(rule: rule, quote: quote)
        XCTAssertNotNil(event)
    }

    func testCustomExpressionEvaluates() {
        let quote = MarketQuote(symbolID: "BTC", price: 62_000, open: 60_000, high: 62_500, low: 59_000, previousClose: 60_000, volume: 1000, timestamp: Date(), freshness: .realTime)
        XCTAssertTrue(AlertEngine.evaluateCustomExpression("PRICE > 60000 AND CHANGE_PCT > 1", quote: quote, candles: []))
        XCTAssertFalse(AlertEngine.evaluateCustomExpression("PRICE < 50000", quote: quote, candles: []))
    }
}
