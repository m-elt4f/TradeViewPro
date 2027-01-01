import XCTest
@testable import ApexTrade

final class PaperTradingEngineTests: XCTestCase {

    private let btc = SymbolCatalog.defaults[0]

    func testMarketOrderAndPnL() throws {
        var engine = PaperTradingEngine(account: PaperAccount(startingBalance: 100_000, cashBalance: 100_000))
        _ = try engine.placeOrder(symbol: btc, side: .buy, type: .market, quantity: 1.0, currentMarketPrice: 50_000, stopLoss: 48_000, takeProfit: 56_000)

        XCTAssertEqual(engine.account.cashBalance, 50_000, accuracy: 1e-6)
        XCTAssertEqual(engine.positions.count, 1)
        XCTAssertEqual(engine.positions[0].riskRewardRatio!, 3.0, accuracy: 1e-6)

        let closed = engine.processPriceTick(symbolID: btc.id, price: 56_500)
        XCTAssertEqual(closed.count, 1)
        XCTAssertEqual(closed[0].exitReason, "Take-Profit Hit")
        XCTAssertEqual(engine.account.cashBalance, 106_500, accuracy: 1e-6)
    }

    func testLimitOrderFillsWhenPriceCrosses() throws {
        var engine = PaperTradingEngine(account: PaperAccount(startingBalance: 50_000, cashBalance: 50_000))
        _ = try engine.placeOrder(symbol: btc, side: .buy, type: .limit, quantity: 0.5, currentMarketPrice: 60_000, limitPrice: 55_000)
        XCTAssertEqual(engine.openOrders.count, 1)

        _ = engine.processPriceTick(symbolID: btc.id, price: 58_000)
        XCTAssertEqual(engine.openOrders.count, 1)

        _ = engine.processPriceTick(symbolID: btc.id, price: 54_900)
        XCTAssertEqual(engine.openOrders.count, 0)
        XCTAssertEqual(engine.positions.count, 1)
    }

    func testPositionSizeCalculator() {
        let res = PaperTradingEngine.calculatePositionSize(accountEquity: 100_000, riskPercent: 1.0, entryPrice: 100, stopLossPrice: 95)
        XCTAssertEqual(res.dollarRisk, 1_000, accuracy: 1e-6)
        XCTAssertEqual(res.units, 200, accuracy: 1e-6)
    }
}
