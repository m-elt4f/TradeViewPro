import Foundation

/// Twelve Data REST provider for Stocks, ETFs, Indices, Forex, and Commodities.
/// Requires a personal API key stored in Keychain (Settings → API Keys) or Config/Secrets.xcconfig.
struct TwelveDataProvider: MarketDataProvider {
    let providerID: DataProviderID = .twelveData
    let freshness: DataFreshness = .delayed // Free tier is typically delayed 1-15m for equities

    private let baseURL = "https://api.twelvedata.com"

    func fetchCandles(symbol: MarketSymbol, timeframe: Timeframe, limit: Int = 250) async throws -> [Candle] {
        guard let apiKey = APIConfiguration.apiKey(for: .twelveData) else {
            throw NetworkError.missingAPIKey("Twelve Data")
        }
        let encodedSymbol = symbol.providerSymbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol.providerSymbol
        guard let url = URL(string: "\(baseURL)/time_series?symbol=\(encodedSymbol)&interval=\(timeframe.twelveDataInterval)&timezone=UTC&outputsize=\(limit)&apikey=\(apiKey)") else {
            throw NetworkError.invalidURL
        }
        let dto = try await HTTPClient.shared.getJSON(TimeSeriesDTO.self, url: url)
        guard let values = dto.values, !values.isEmpty else {
            throw NetworkError.noData
        }

        let df1 = DateFormatter()
        df1.locale = Locale(identifier:"en_US_POSIX")
        df1.dateFormat = "yyyy-MM-dd HH:mm:ss"
        df1.timeZone = TimeZone(identifier: "UTC")
        let df2 = DateFormatter()
        df2.locale = Locale(identifier:"en_US_POSIX")
        df2.dateFormat = "yyyy-MM-dd"
        df2.timeZone = TimeZone(identifier: "UTC")

        return values.compactMap { v -> Candle? in
            guard let o = Double(v.open), let h = Double(v.high),
                  let l = Double(v.low), let c = Double(v.close),
                  let date = df1.date(from: v.datetime) ?? df2.date(from: v.datetime) else {
                return nil
            }
            let vol = Double(v.volume ?? "0") ?? 0
            return Candle(timestamp: date, open: o, high: h, low: l, close: c, volume: vol)
        }.sorted { $0.timestamp < $1.timestamp }
    }

    func fetchQuote(symbol: MarketSymbol) async throws -> MarketQuote {
        guard let apiKey = APIConfiguration.apiKey(for: .twelveData) else {
            throw NetworkError.missingAPIKey("Twelve Data")
        }
        let encodedSymbol = symbol.providerSymbol.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? symbol.providerSymbol
        guard let url = URL(string: "\(baseURL)/quote?symbol=\(encodedSymbol)&apikey=\(apiKey)") else {
            throw NetworkError.invalidURL
        }
        let dto = try await HTTPClient.shared.getJSON(QuoteDTO.self, url: url)
        guard let price = Double(dto.close),
              let open = Double(dto.open),
              let high = Double(dto.high),
              let low = Double(dto.low),
              let prev = Double(dto.previous_close ?? dto.open),
              [price,open,high,low,prev].allSatisfy({ $0.isFinite && $0 > 0 }), high >= low else {
            throw NetworkError.decodingFailed("Invalid quote response from Twelve Data")
        }
        return MarketQuote(
            symbolID: symbol.id,
            price: price,
            open: open,
            high: high,
            low: low,
            previousClose: prev,
            volume: Double(dto.volume ?? "0") ?? 0,
            timestamp: Date(),
            freshness: .delayed
        )
    }

    private struct TimeSeriesDTO: Decodable {
        let values: [ValueDTO]?
    }
    private struct ValueDTO: Decodable {
        let datetime: String
        let open: String
        let high: String
        let low: String
        let close: String
        let volume: String?
    }
    private struct QuoteDTO: Decodable {
        let open: String
        let high: String
        let low: String
        let close: String
        let previous_close: String?
        let volume: String?
    }
}
