import Foundation

// MARK: - Asset Classification

enum AssetClass: String, Codable, CaseIterable, Identifiable, Sendable {
    case crypto = "Crypto"
    case altcoin = "Altcoins"
    case forex = "Forex"
    case stock = "Stocks"
    case etf = "ETFs"
    case index = "Indices"
    case commodity = "Commodities"

    var id: String { rawValue }

    var symbolIcon: String {
        switch self {
        case .crypto: return "bitcoinsign.circle.fill"
        case .altcoin: return "hexagon.fill"
        case .forex: return "dollarsign.arrow.circlepath"
        case .stock: return "building.2.fill"
        case .etf: return "square.stack.3d.up.fill"
        case .index: return "chart.line.uptrend.xyaxis"
        case .commodity: return "flame.fill"
        }
    }
}

enum DataFreshness: String, Codable, Sendable {
    case realTime = "Real-Time"
    case delayed = "Delayed"
    case cached = "Cached"
    case unavailable = "Unavailable"

    var badgeText: String {
        switch self {
        case .realTime: return "LIVE"
        case .delayed: return "DELAYED"
        case .cached: return "CACHED"
        case .unavailable: return "OFFLINE"
        }
    }
}

enum DataProviderID: String, Codable, CaseIterable, Identifiable, Sendable {
    case kraken = "Kraken"
    case binance = "Binance"
    case coinbase = "Coinbase"
    case twelveData = "Twelve Data"
    case finnhub = "Finnhub"

    var id: String { rawValue }

    var requiresAPIKey: Bool {
        switch self {
        case .binance, .coinbase, .kraken: return false
        case .twelveData, .finnhub: return true
        }
    }
}

// MARK: - Symbol & Quote

struct MarketSymbol: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let ticker: String
    let displayName: String
    let exchange: String
    let assetClass: AssetClass
    let quoteCurrency: String
    let provider: DataProviderID
    let providerSymbol: String
    let pricePrecision: Int

    init(
        ticker: String,
        displayName: String,
        exchange: String,
        assetClass: AssetClass,
        quoteCurrency: String = "USD",
        provider: DataProviderID,
        providerSymbol: String? = nil,
        pricePrecision: Int = 2
    ) {
        self.id = "\(provider.rawValue):\(exchange):\(ticker)"
        self.ticker = ticker
        self.displayName = displayName
        self.exchange = exchange
        self.assetClass = assetClass
        self.quoteCurrency = quoteCurrency
        self.provider = provider
        self.providerSymbol = providerSymbol ?? ticker
        self.pricePrecision = pricePrecision
    }
}

struct MarketQuote: Codable, Sendable, Equatable {
    let symbolID: String
    let price: Double
    let open: Double
    let high: Double
    let low: Double
    let previousClose: Double
    let volume: Double
    let timestamp: Date
    let freshness: DataFreshness

    var change: Double { price - previousClose }
    var changePercent: Double {
        guard previousClose != 0 else { return 0 }
        return ((price - previousClose) / previousClose) * 100.0
    }
    var isPositive: Bool { change >= 0 }
}

// MARK: - OHLCV Candle

struct Candle: Identifiable, Codable, Hashable, Sendable {
    var id: Date { timestamp }
    let timestamp: Date
    let open: Double
    let high: Double
    let low: Double
    let close: Double
    let volume: Double

    var isBullish: Bool { close >= open }
    var typicalPrice: Double { (high + low + close) / 3.0 }
    var hl2: Double { (high + low) / 2.0 }
    var range: Double { high - low }
}

// MARK: - Chart Types & Timeframes

enum ChartType: String, Codable, CaseIterable, Identifiable, Sendable {
    case candlestick = "Candles"
    case hollowCandles = "Hollow"
    case heikinAshi = "Heikin Ashi"
    case bars = "Bars"
    case line = "Line"
    case area = "Area"
    case baseline = "Baseline"
    case volume = "Volume candles"
    case range = "Range bars"
    case kagi = "Kagi"
    case pointFigure = "Point & Figure"
    case renko = "Renko"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .candlestick: return "chart.bar.fill"
        case .hollowCandles: return "chart.bar"
        case .heikinAshi: return "waveform.path.ecg"
        case .bars: return "align.vertical.center"
        case .line: return "chart.xyaxis.line"
        case .area: return "mountain.2.fill"
        case .baseline: return "arrow.up.and.down.text.horizontal"
        case .volume, .range, .kagi, .pointFigure: return "chart.bar.xaxis"
        case .renko: return "square.grid.3x3.fill"
        }
    }
}

enum Timeframe: String, Codable, CaseIterable, Identifiable, Sendable {
    case s1 = "1s"
    case m1 = "1m"
    case m3 = "3m"
    case m5 = "5m"
    case m15 = "15m"
    case m30 = "30m"
    case m45 = "45m"
    case h1 = "1h"
    case h2 = "2h"
    case h4 = "4h"
    case d1 = "1D"
    case w1 = "1W"
    case M1 = "1M"

    var id: String { rawValue }

    var seconds: TimeInterval {
        switch self {
        case .s1: return 1
        case .m1: return 60
        case .m3: return 180
        case .m5: return 300
        case .m15: return 900
        case .m30: return 1_800
        case .m45: return 2_700
        case .h1: return 3_600
        case .h2: return 7_200
        case .h4: return 14_400
        case .d1: return 86_400
        case .w1: return 604_800
        case .M1: return 2_592_000
        }
    }

    var binanceInterval: String? {
        switch self {
        case .s1: return "1s"
        case .m1: return "1m"
        case .m3: return "3m"
        case .m5: return "5m"
        case .m15: return "15m"
        case .m30: return "30m"
        case .m45: return nil // Synthesized from 15m candles
        case .h1: return "1h"
        case .h2: return "2h"
        case .h4: return "4h"
        case .d1: return "1d"
        case .w1: return "1w"
        case .M1: return "1M"
        }
    }

    var twelveDataInterval: String {
        switch self {
        case .s1: return "1min"
        case .m1: return "1min"
        case .m3: return "5min"
        case .m5: return "5min"
        case .m15: return "15min"
        case .m30: return "30min"
        case .m45: return "45min"
        case .h1: return "1h"
        case .h2: return "2h"
        case .h4: return "4h"
        case .d1: return "1day"
        case .w1: return "1week"
        case .M1: return "1month"
        }
    }

    var coinbaseGranularity: Int? {
        switch self {
        case .m1, .m3: return 60
        case .m30, .m45: return 900
        case .w1, .M1: return 86400
        case .m5: return 300
        case .m15: return 900
        case .h1: return 3_600
        case .h2: return 3_600 // Aggregated
        case .h4: return 3_600 // Aggregated
        case .d1: return 86_400
        default: return nil
        }
    }

    var supportsSubMinuteNote: Bool {
        self == .s1
    }
}

// MARK: - Watchlist

struct Watchlist: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var name: String
    var symbolIDs: [String]
    var createdAt: Date = Date()
}

// MARK: - Default Catalog

enum SymbolCatalog {
    static let defaults: [MarketSymbol] = [
        // Major Cryptocurrencies
        MarketSymbol(ticker: "BTCUSDT", displayName: "Bitcoin", exchange: "BINANCE", assetClass: .crypto, quoteCurrency: "USDT", provider: .binance, providerSymbol: "BTCUSDT", pricePrecision: 2),
        MarketSymbol(ticker: "ETHUSDT", displayName: "Ethereum", exchange: "BINANCE", assetClass: .crypto, quoteCurrency: "USDT", provider: .binance, providerSymbol: "ETHUSDT", pricePrecision: 2),
        MarketSymbol(ticker: "SOLUSDT", displayName: "Solana", exchange: "BINANCE", assetClass: .crypto, quoteCurrency: "USDT", provider: .binance, providerSymbol: "SOLUSDT", pricePrecision: 2),
        MarketSymbol(ticker: "BNBUSDT", displayName: "BNB", exchange: "BINANCE", assetClass: .crypto, quoteCurrency: "USDT", provider: .binance, providerSymbol: "BNBUSDT", pricePrecision: 2),
        // Altcoins
        MarketSymbol(ticker: "XRPUSDT", displayName: "XRP", exchange: "BINANCE", assetClass: .altcoin, quoteCurrency: "USDT", provider: .binance, providerSymbol: "XRPUSDT", pricePrecision: 4),
        MarketSymbol(ticker: "ADAUSDT", displayName: "Cardano", exchange: "BINANCE", assetClass: .altcoin, quoteCurrency: "USDT", provider: .binance, providerSymbol: "ADAUSDT", pricePrecision: 4),
        MarketSymbol(ticker: "AVAXUSDT", displayName: "Avalanche", exchange: "BINANCE", assetClass: .altcoin, quoteCurrency: "USDT", provider: .binance, providerSymbol: "AVAXUSDT", pricePrecision: 2),
        MarketSymbol(ticker: "LINKUSDT", displayName: "Chainlink", exchange: "BINANCE", assetClass: .altcoin, quoteCurrency: "USDT", provider: .binance, providerSymbol: "LINKUSDT", pricePrecision: 3),
        MarketSymbol(ticker: "DOTUSDT", displayName: "Polkadot", exchange: "BINANCE", assetClass: .altcoin, quoteCurrency: "USDT", provider: .binance, providerSymbol: "DOTUSDT", pricePrecision: 3),
        // US-accessible Coinbase Backup Pairs
        MarketSymbol(ticker: "BTC-USD", displayName: "Bitcoin (Coinbase)", exchange: "COINBASE", assetClass: .crypto, quoteCurrency: "USD", provider: .coinbase, providerSymbol: "BTC-USD", pricePrecision: 2),
        MarketSymbol(ticker: "ETH-USD", displayName: "Ethereum (Coinbase)", exchange: "COINBASE", assetClass: .crypto, quoteCurrency: "USD", provider: .coinbase, providerSymbol: "ETH-USD", pricePrecision: 2),
        // Stocks (Twelve Data / Finnhub API Key required)
        MarketSymbol(ticker: "AAPL", displayName: "Apple Inc.", exchange: "NASDAQ", assetClass: .stock, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "NVDA", displayName: "NVIDIA Corp.", exchange: "NASDAQ", assetClass: .stock, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "MSFT", displayName: "Microsoft Corp.", exchange: "NASDAQ", assetClass: .stock, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "AMZN", displayName: "Amazon.com Inc.", exchange: "NASDAQ", assetClass: .stock, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "TSLA", displayName: "Tesla Inc.", exchange: "NASDAQ", assetClass: .stock, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "GOOGL", displayName: "Alphabet Inc.", exchange: "NASDAQ", assetClass: .stock, provider: .twelveData, pricePrecision: 2),
        // ETFs
        MarketSymbol(ticker: "SPY", displayName: "SPDR S&P 500 ETF", exchange: "NYSE", assetClass: .etf, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "QQQ", displayName: "Invesco QQQ Trust", exchange: "NASDAQ", assetClass: .etf, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "GLD", displayName: "SPDR Gold Shares", exchange: "NYSE", assetClass: .etf, provider: .twelveData, pricePrecision: 2),
        // Indices
        MarketSymbol(ticker: "SPX", displayName: "S&P 500 Index", exchange: "INDEX", assetClass: .index, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "NDX", displayName: "Nasdaq 100 Index", exchange: "INDEX", assetClass: .index, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "DJI", displayName: "Dow Jones Industrial", exchange: "INDEX", assetClass: .index, provider: .twelveData, pricePrecision: 2),
        // Forex
        MarketSymbol(ticker: "EUR/USD", displayName: "Euro / US Dollar", exchange: "FX", assetClass: .forex, provider: .twelveData, pricePrecision: 5),
        MarketSymbol(ticker: "GBP/USD", displayName: "British Pound / USD", exchange: "FX", assetClass: .forex, provider: .twelveData, pricePrecision: 5),
        MarketSymbol(ticker: "USD/JPY", displayName: "US Dollar / Yen", exchange: "FX", assetClass: .forex, provider: .twelveData, pricePrecision: 3),
        // Commodities
        MarketSymbol(ticker: "XAU/USD", displayName: "Gold Spot", exchange: "COMMODITY", assetClass: .commodity, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "XAG/USD", displayName: "Silver Spot", exchange: "COMMODITY", assetClass: .commodity, provider: .twelveData, pricePrecision: 3),
        MarketSymbol(ticker: "WTI/USD", displayName: "WTI Crude Oil", exchange: "COMMODITY", assetClass: .commodity, provider: .twelveData, pricePrecision: 2)
    ] + ["BTC", "ETH", "SOL", "XRP"].map {
        MarketSymbol(ticker: $0 + "/USD", displayName: $0, exchange: "KRAKEN", assetClass: .crypto,
                     provider: .kraken, providerSymbol: $0 + "/USD", pricePrecision: $0 == "XRP" ? 4 : 2)
    } + ["SOL","XRP","ADA","LINK","AVAX","DOGE","LTC","BCH","DOT","UNI","AAVE","ATOM","NEAR","SUI"].map {
        MarketSymbol(ticker: $0 + "-USD", displayName: $0, exchange: "COINBASE", assetClass: .crypto,
                     provider: .coinbase, pricePrecision: 4)
    }

    static func symbol(forID id: String) -> MarketSymbol? {
        defaults.first { $0.id == id }
    }
}
