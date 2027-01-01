import Foundation

/// Public Coinbase Exchange REST + WebSocket provider (US-accessible, no API key required for public market data).
struct CoinbaseProvider: MarketDataProvider {
    let providerID: DataProviderID = .coinbase
    let freshness: DataFreshness = .realTime

    private let baseURL = "https://api.exchange.coinbase.com"

    func fetchCandles(symbol: MarketSymbol, timeframe: Timeframe, limit: Int = 300) async throws -> [Candle] {
        let granularity = timeframe.coinbaseGranularity ?? 3_600
        guard let url = URL(string: "\(baseURL)/products/\(symbol.providerSymbol)/candles?granularity=\(granularity)") else {
            throw NetworkError.invalidURL
        }
        let data = try await HTTPClient.shared.getData(url: url, headers: ["User-Agent": "ApexTrade-iOS/1.0"])
        guard let rows = try JSONSerialization.jsonObject(with: data) as? [[Double]] else {
            throw NetworkError.decodingFailed("Expected Coinbase candle array")
        }
        // Coinbase format: [time, low, high, open, close, volume] newest first
        let rawCandles = rows.prefix(limit).compactMap { r -> Candle? in
            guard r.count >= 6 else { return nil }
            return Candle(
                timestamp: Date(timeIntervalSince1970: r[0]),
                open: r[3], high: r[2], low: r[1], close: r[4], volume: r[5]
            )
        }.sorted { $0.timestamp < $1.timestamp }

        if timeframe == .h2 || timeframe == .h4 || timeframe == .m45 || timeframe == .m30 {
            return ChartTransformations.aggregate(rawCandles, targetIntervalSeconds: timeframe.seconds)
        }
        return rawCandles
    }

    func fetchQuote(symbol: MarketSymbol) async throws -> MarketQuote {
        guard let statsURL = URL(string: "\(baseURL)/products/\(symbol.providerSymbol)/stats"),
              let tickerURL = URL(string: "\(baseURL)/products/\(symbol.providerSymbol)/ticker") else {
            throw NetworkError.invalidURL
        }
        async let statsData = HTTPClient.shared.getJSON(CoinbaseStatsDTO.self, url: statsURL, headers: ["User-Agent": "ApexTrade-iOS/1.0"])
        async let tickerData = HTTPClient.shared.getJSON(CoinbaseTickerDTO.self, url: tickerURL, headers: ["User-Agent": "ApexTrade-iOS/1.0"])

        let (stats, ticker) = try await (statsData, tickerData)
        guard let price = Double(ticker.price),
              let open = Double(stats.open),
              let high = Double(stats.high),
              let low = Double(stats.low),
              let vol = Double(stats.volume) else {
            throw NetworkError.decodingFailed("Invalid numeric strings in Coinbase quote")
        }

        return MarketQuote(
            symbolID: symbol.id,
            price: price,
            open: open,
            high: high,
            low: low,
            previousClose: open,
            volume: vol,
            timestamp: Date(),
            freshness: .realTime
        )
    }

    static func streamURL() -> URL? {
        URL(string: "wss://ws-feed.exchange.coinbase.com")
    }

    static func subscribePayload(productID: String) -> String {
        "{\"type\":\"subscribe\",\"product_ids\":[\"\(productID)\"],\"channels\":[\"ticker\"]}"
    }

    private struct CoinbaseStatsDTO: Decodable {
        let open: String
        let high: String
        let low: String
        let volume: String
    }

    private struct CoinbaseTickerDTO: Decodable {
        let price: String
    }
}
