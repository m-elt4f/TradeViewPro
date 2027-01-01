import Foundation

/// Public Binance REST + WebSocket provider for real-time crypto spot data (no API key required for public feeds).
/// Note: Binance.com may be region-restricted in some jurisdictions (e.g., US); CoinbaseProvider is included as a US-accessible fallback.
struct BinanceProvider: MarketDataProvider {
    let providerID: DataProviderID = .binance
    let freshness: DataFreshness = .realTime

    private let baseURL = "https://api.binance.com/api/v3"

    func fetchCandles(symbol: MarketSymbol, timeframe: Timeframe, limit: Int = 300) async throws -> [Candle] {
        try await page(symbol, timeframe: timeframe, limit: limit, before: nil)
    }

    func page(_ symbol: MarketSymbol, timeframe: Timeframe, limit: Int, before: Date?) async throws -> [Candle] {
        let suffix = before.map { "&endTime=" + String(Int64($0.timeIntervalSince1970 * 1000) - 1) } ?? ""
        let needs45mAggregation = timeframe == .m45
        let interval = needs45mAggregation ? "15m" : (timeframe.binanceInterval ?? "1h")
        let fetchLimit = needs45mAggregation ? min(1000, limit * 3) : min(1000, limit)

        guard let url = URL(string: "\(baseURL)/klines?symbol=\(symbol.providerSymbol)&interval=\(interval)&limit=\(fetchLimit)\(suffix)") else {
            throw NetworkError.invalidURL
        }

        let data = try await HTTPClient.shared.getData(url: url)
        guard let rawArray = try JSONSerialization.jsonObject(with: data) as? [[Any]] else {
            throw NetworkError.decodingFailed("Expected Binance kline array")
        }

        let candles: [Candle] = rawArray.compactMap { row in
            guard row.count >= 6,
                  let openTimeMs = row[0] as? Double,
                  let openStr = row[1] as? String, let open = Double(openStr),
                  let highStr = row[2] as? String, let high = Double(highStr),
                  let lowStr = row[3] as? String, let low = Double(lowStr),
                  let closeStr = row[4] as? String, let close = Double(closeStr),
                  let volStr = row[5] as? String, let vol = Double(volStr) else {
                return nil
            }
            return Candle(
                timestamp: Date(timeIntervalSince1970: openTimeMs / 1000.0),
                open: open, high: high, low: low, close: close, volume: vol
            )
        }

        return needs45mAggregation
            ? ChartTransformations.aggregate(candles, targetIntervalSeconds: Timeframe.m45.seconds)
            : candles
    }

    func fetchQuote(symbol: MarketSymbol) async throws -> MarketQuote {
        guard let url = URL(string: "\(baseURL)/ticker/24hr?symbol=\(symbol.providerSymbol)") else {
            throw NetworkError.invalidURL
        }
        let dto = try await HTTPClient.shared.getJSON(BinanceTickerDTO.self, url: url)
        guard let price = Double(dto.lastPrice),
              let open = Double(dto.openPrice),
              let high = Double(dto.highPrice),
              let low = Double(dto.lowPrice),
              let prev = Double(dto.prevClosePrice),
              let vol = Double(dto.volume) else {
            throw NetworkError.decodingFailed("Invalid numeric strings in Binance ticker")
        }
        return MarketQuote(
            symbolID: symbol.id,
            price: price,
            open: open,
            high: high,
            low: low,
            previousClose: prev,
            volume: vol,
            timestamp: Date(timeIntervalSince1970: dto.closeTime / 1000),
            freshness: .realTime
        )
    }

    private struct BinanceTickerDTO: Decodable {
        let closeTime: Double
        let lastPrice: String
        let openPrice: String
        let highPrice: String
        let lowPrice: String
        let prevClosePrice: String
        let volume: String
    }
}
