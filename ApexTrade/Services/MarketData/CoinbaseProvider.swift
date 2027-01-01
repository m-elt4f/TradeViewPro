import Foundation

/// Public Coinbase Exchange REST + WebSocket provider (US-accessible, no API key required for public market data).
struct CoinbaseProvider: MarketDataProvider {
    let providerID: DataProviderID = .coinbase
    let freshness: DataFreshness = .realTime

    private let baseURL = "https://api.exchange.coinbase.com"

    func fetchCandles(symbol: MarketSymbol, timeframe: Timeframe, limit: Int = 300) async throws -> [Candle] {
        if timeframe == .s1 {
            guard let url = URL(string:"\(baseURL)/products/\(symbol.providerSymbol)/trades?limit=1000") else { throw NetworkError.invalidURL }
            let data = try await HTTPClient.shared.getData(url:url,headers:["User-Agent":"ApexTrade/1"])
            let trades = try JSONDecoder().decode([RecentTrade].self,from:data)
            return History.seconds(trades.compactMap { row -> TradePrint? in
                guard let time = TradePrint.date(row.time), let price = Double(row.price), let size = Double(row.size) else { return nil }
                return TradePrint(id:row.trade_id,time:time,price:price,size:size,buy:row.side == "sell")
            })
        }
        guard let step = timeframe.coinbaseGranularity else { throw NetworkError.noData }
        return History.aggregate(try await page(symbol, step: step, before: nil), timeframe)
    }

    func page(_ symbol: MarketSymbol, step: Int, before: Date?) async throws -> [Candle] {
        var endpoint = "\(baseURL)/products/\(symbol.providerSymbol)/candles?granularity=\(step)"
        if let end = before {
            let start = end.addingTimeInterval(-Double(step * 299))
            endpoint += "&start=\(start.ISO8601Format())&end=\(end.ISO8601Format())"
        }
        guard let url = URL(string: endpoint) else { throw NetworkError.invalidURL }
        let data = try await HTTPClient.shared.getData(url: url, headers: ["User-Agent":"ApexTrade/1"])
        return try Self.decode(data)
    }

    static func decode(_ data: Data) throws -> [Candle] {
        let rows = try JSONDecoder().decode([[Double]].self, from: data)
        return History.merge([], rows.compactMap { r in
            guard r.count >= 6 else { return nil }
            return Candle(timestamp: Date(timeIntervalSince1970: r[0]), open: r[3], high: r[2],
                          low: r[1], close: r[4], volume: r[5])
        })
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
              let vol = Double(stats.volume), let time = TradePrint.date(ticker.time),
              [price,open,high,low,vol].allSatisfy({ $0.isFinite }), min(price,open,low) > 0, high >= low, vol >= 0 else {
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
            timestamp: time,
            freshness: abs(time.timeIntervalSinceNow) < 60 ? .realTime : .cached
        )
    }

    private struct RecentTrade: Decodable {
        let trade_id: Int64
        let time, price, size, side: String
    }

    private struct CoinbaseStatsDTO: Decodable {
        let open: String
        let high: String
        let low: String
        let volume: String
    }

    private struct CoinbaseTickerDTO: Decodable {
        let time: String
        let price: String
    }
}
