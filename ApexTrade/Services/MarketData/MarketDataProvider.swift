import Foundation

protocol MarketDataProvider: Sendable {
    var providerID: DataProviderID { get }
    var freshness: DataFreshness { get }
    func fetchCandles(symbol: MarketSymbol, timeframe: Timeframe, limit: Int) async throws -> [Candle]
    func fetchQuote(symbol: MarketSymbol) async throws -> MarketQuote
}
