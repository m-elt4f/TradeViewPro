import Foundation

/// Central orchestrator coordinating REST providers, WebSocket streaming, disk caching, and data-freshness tagging.
actor MarketDataManager {
    static let shared = MarketDataManager()

    private let binance = BinanceProvider()
    private let coinbase = CoinbaseProvider()
    private let twelveData = TwelveDataProvider()
    private let finnhub = FinnhubProvider()
    private let wsClient = WebSocketClient()

    private var quoteCache: [String: MarketQuote] = [:]

    func fetchCandles(symbol: MarketSymbol, timeframe: Timeframe, limit: Int = 300) async throws -> (candles: [Candle], freshness: DataFreshness) {
        let cacheKey = "candles_\(symbol.id)_\(timeframe.rawValue)"
        let provider = resolveProvider(for: symbol)

        do {
            let candles = try await provider.fetchCandles(symbol: symbol, timeframe: timeframe, limit: limit)
            try? await LocalStore.shared.save(candles, key: cacheKey, isCache: true)
            return (candles, provider.freshness)
        } catch {
            // If Binance fails (e.g. geo-restriction), try Coinbase for BTC/ETH
            if symbol.provider == .binance, let cbPair = coinbaseFallback(for: symbol.ticker) {
                let fallbackSymbol = MarketSymbol(
                    ticker: cbPair,
                    displayName: symbol.displayName,
                    exchange: "COINBASE",
                    assetClass: symbol.assetClass,
                    quoteCurrency: "USD",
                    provider: .coinbase,
                    providerSymbol: cbPair,
                    pricePrecision: symbol.pricePrecision
                )
                if let fallbackCandles = try? await coinbase.fetchCandles(symbol: fallbackSymbol, timeframe: timeframe, limit: limit) {
                    try? await LocalStore.shared.save(fallbackCandles, key: cacheKey, isCache: true)
                    return (fallbackCandles, .realTime)
                }
            }

            if let cached = await LocalStore.shared.load([Candle].self, key: cacheKey, isCache: true), !cached.isEmpty {
                return (cached, .cached)
            }
            throw error
        }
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

    func startLivePriceStream(for symbol: MarketSymbol, onPriceUpdate: @escaping @Sendable (Double, Date) -> Void) async {
        switch symbol.provider {
        case .binance:
            guard let url = BinanceProvider.streamURL(for: symbol) else { return }
            await wsClient.connect(url: url) { text in
                guard let data = text.data(using: .utf8),
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let closeStr = json["c"] as? String,
                      let price = Double(closeStr) else { return }
                onPriceUpdate(price, Date())
            }
        case .coinbase:
            guard let url = CoinbaseProvider.streamURL() else { return }
            let sub = CoinbaseProvider.subscribePayload(productID: symbol.providerSymbol)
            await wsClient.connect(url: url, initialMessage: sub) { text in
                guard let data = text.data(using: .utf8),
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let priceStr = json["price"] as? String,
                      let price = Double(priceStr) else { return }
                onPriceUpdate(price, Date())
            }
        case .twelveData, .finnhub:
            await wsClient.disconnect()
        }
    }

    func stopLiveStream() async {
        await wsClient.disconnect()
    }

    func fetchNews() async throws -> [MarketNewsArticle] {
        try await finnhub.fetchMarketNews()
    }

    func fetchEconomicCalendar() async throws -> [EconomicCalendarEvent] {
        try await finnhub.fetchEconomicCalendar()
    }

    private func resolveProvider(for symbol: MarketSymbol) -> any MarketDataProvider {
        switch symbol.provider {
        case .binance: return binance
        case .coinbase: return coinbase
        case .twelveData, .finnhub: return twelveData
        }
    }

    private func coinbaseFallback(for binanceTicker: String) -> String? {
        switch binanceTicker {
        case "BTCUSDT": return "BTC-USD"
        case "ETHUSDT": return "ETH-USD"
        case "SOLUSDT": return "SOL-USD"
        case "AVAXUSDT": return "AVAX-USD"
        case "LINKUSDT": return "LINK-USD"
        case "ADAUSDT": return "ADA-USD"
        case "XRPUSDT": return "XRP-USD"
        default: return nil
        }
    }
}
