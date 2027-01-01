import Foundation

/// Central orchestrator coordinating REST providers, WebSocket streaming, disk caching, and data-freshness tagging.
actor MarketDataManager {
    static let shared = MarketDataManager()

    private let binance = BinanceProvider()
    private let coinbase = CoinbaseProvider()
    private let twelveData = TwelveDataProvider()
    private let finnhub = FinnhubProvider()
    private let kraken = KrakenProvider()

    private var quoteCache: [String: MarketQuote] = [:]

    func fetchCandles(symbol: MarketSymbol, timeframe: Timeframe, limit: Int = 300) async throws -> (candles: [Candle], freshness: DataFreshness) {
        let key = "ohlc_v2_\(symbol.id)_\(timeframe.rawValue)"
        let provider = resolveProvider(for: symbol)
        do {
            guard timeframe != .s1 || symbol.provider == .binance,
                  symbol.provider != .twelveData || timeframe != .m3 else { throw NetworkError.noData }
            let fresh = try await provider.fetchCandles(symbol: symbol, timeframe: timeframe, limit: limit)
            guard !History.merge([],fresh).isEmpty else { throw NetworkError.noData }
            let old = await LocalStore.shared.load([Candle].self, key: key, isCache: true) ?? []
            let merged = History.merge(old,fresh)
            try? await LocalStore.shared.save(merged, key: key, isCache: true)
            return (merged, provider.freshness)
        } catch {
            if let cached = await LocalStore.shared.load([Candle].self, key: key, isCache: true), !cached.isEmpty {
                return (cached, .cached)
            }
            throw error
        }
    }

    func older(_ symbol: MarketSymbol, _ tf: Timeframe, before: Date, count: Int) async throws -> [Candle] {
        var cursor = before
        var pages: [Candle] = []
        let key = "ohlc_v2_\(symbol.id)_\(tf.rawValue)"
        while pages.count + count < 40_000 {
            try Task.checkCancellation()
            let page: [Candle]
            do {
                if symbol.provider == .coinbase, let step = tf.coinbaseGranularity {
                    // Fetch complete output buckets, including a possibly partial oldest bucket.
                    let end = cursor.addingTimeInterval(tf == .M1 ? 31*86400 : tf.seconds).addingTimeInterval(-1)
                    let rows = try await coinbase.page(symbol, step: step, before: end)
                    page = History.aggregate(rows,tf).filter { $0.timestamp <= cursor }
                } else if symbol.provider == .binance {
                    let end = tf == .m45 ? cursor.addingTimeInterval(tf.seconds) : cursor
                    page = try await binance.page(symbol, timeframe: tf, limit: 1000, before: end)
                } else { break }
            } catch {
                if pages.isEmpty { throw error }
                break
            }
            guard let first = page.first, first.timestamp < cursor else { break }
            cursor = first.timestamp
            pages.append(contentsOf: page)
            if pages.count >= 40_000 - count { break }
        }
        try Task.checkCancellation()
        let current = await LocalStore.shared.load([Candle].self, key: key, isCache: true) ?? []
        let result = History.merge(current,pages)
        try await LocalStore.shared.save(result, key: key, isCache: true)
        return result
    }

    func fetchQuote(symbol: MarketSymbol) async throws -> MarketQuote {
        let provider = resolveProvider(for: symbol)
        do {
            let quote = try await provider.fetchQuote(symbol: symbol)
            quoteCache[symbol.id] = quote
            return quote
        } catch {
            if let existing = quoteCache[symbol.id] {
                return MarketQuote(
                    symbolID: existing.symbolID,
                    price: existing.price,
                    open: existing.open,
                    high: existing.high,
                    low: existing.low,
                    previousClose: existing.previousClose,
                    volume: existing.volume,
                    timestamp: existing.timestamp,
                    freshness: .cached
                )
            }
            throw error
        }
    }

    func fetchNews() async throws -> [MarketNewsArticle] {
        try await finnhub.fetchMarketNews()
    }

    func fetchEconomicCalendar() async throws -> [EconomicCalendarEvent] {
        try await finnhub.fetchEconomicCalendar()
    }

    private func resolveProvider(for symbol: MarketSymbol) -> any MarketDataProvider {
        switch symbol.provider {
        case .kraken: return kraken
        case .binance: return binance
        case .coinbase: return coinbase
        case .twelveData, .finnhub: return twelveData
        }
    }

}
