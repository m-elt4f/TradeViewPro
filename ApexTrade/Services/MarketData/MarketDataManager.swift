import Foundation

/// Central orchestrator coordinating REST providers, WebSocket streaming, disk caching, and data-freshness tagging.
actor MarketDataManager {
    static let shared = MarketDataManager()

    private let coinbase = CoinbaseProvider()
    private let overrides: [DataProviderID:any MarketDataProvider]
    private let store: LocalStore

    init(overrides: [DataProviderID:any MarketDataProvider] = [:], store: LocalStore = .shared) {
        self.overrides = overrides
        self.store = store
    }
    private let twelveData = TwelveDataProvider()
    private let finnhub = FinnhubProvider()
    private let kraken = KrakenProvider()

    private var quoteCache: [String: MarketQuote] = [:]

    struct HistoryResult: Sendable {
        let candles: [Candle]
        let freshness: DataFreshness
        let symbol: MarketSymbol
    }

    func fetchCandles(symbol: MarketSymbol, timeframe: Timeframe, limit: Int = 300,
                      fallback: Bool = true) async throws -> HistoryResult {
        guard symbol.supports(timeframe) else { throw NetworkError.noData }
        let routes = fallback ? symbol.routes : [symbol]
        var failure: Error = NetworkError.noData
        for route in routes {
            try Task.checkCancellation()
            let provider = resolveProvider(for:route)
            do {
                let fresh = try await provider.fetchCandles(symbol:route,timeframe:timeframe,limit:limit)
                try Task.checkCancellation()
                guard !History.merge([],fresh).isEmpty else { throw NetworkError.noData }
                let key = "ohlc_v2_\(route.id)_\(timeframe.rawValue)"
                let old = await store.load([Candle].self,key:key,isCache:true) ?? []
                let merged = History.merge(old,fresh)
                try Task.checkCancellation()
                try? await store.save(merged,key:key,isCache:true)
                return HistoryResult(candles:merged,freshness:provider.freshness,symbol:route)
            } catch { failure = error }
        }
        for route in routes {
            try Task.checkCancellation()
            let key = "ohlc_v2_\(route.id)_\(timeframe.rawValue)"
            if let cached = await store.load([Candle].self,key:key,isCache:true) {
                let safe = History.merge([],cached)
                if !safe.isEmpty { return HistoryResult(candles:safe,freshness:.cached,symbol:route) }
            }
        }
        throw failure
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
                } else { break }
            } catch {
                if pages.isEmpty { throw error }
                break
            }
            guard let first = page.first, first.timestamp < cursor else { break }
            cursor = first.timestamp
            if pages.first?.timestamp == page.last?.timestamp { pages.removeFirst() }
            pages.insert(contentsOf:page,at:0)
            if pages.count >= 40_000 - count { break }
        }
        try Task.checkCancellation()
        let current = await store.load([Candle].self, key: key, isCache: true) ?? []
        let result = History.merge(current,pages)
        try await store.save(result, key: key, isCache: true)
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
        if let provider = overrides[symbol.provider] { return provider }
        switch symbol.provider {
        case .kraken: return kraken
        case .coinbase: return coinbase
        case .twelveData, .finnhub: return twelveData
        }
    }

}
