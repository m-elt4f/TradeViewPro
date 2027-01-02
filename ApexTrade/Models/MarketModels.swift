import Foundation

// MARK: - Asset Classification

enum AssetClass: String, Codable, CaseIterable, Identifiable, Sendable {
    case crypto = "Crypto"
    case altcoin = "Altcoins"
    case currencyIndex = "Currency Indices"
    case bond = "Bonds & Yields"
    case forex = "Forex"
    case stock = "Stocks"
    case etf = "ETFs"
    case index = "Indices"
    case commodity = "Commodities"

    var id: String { rawValue }

    var symbolIcon: String {
        switch self {
        case .crypto: return "circle.hexagongrid.fill"
        case .altcoin: return "hexagon.fill"
        case .currencyIndex: return "globe"
        case .bond: return "building.columns"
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
    case snapshot = "Snapshot"
    case delayed = "Delayed"
    case cached = "Cached"
    case unavailable = "Unavailable"

    var badgeText: String {
        switch self {
        case .realTime: return "LIVE"
        case .snapshot: return "REST"
        case .delayed: return "DELAYED"
        case .cached: return "CACHED"
        case .unavailable: return "OFFLINE"
        }
    }
}

enum DataProviderID: String, Codable, CaseIterable, Identifiable, Sendable {
    case kraken = "Kraken"
    case coinbase = "Coinbase"
    case twelveData = "Twelve Data"
    case metals = "Gold API"
    case official = "Official daily"
    case finnhub = "Finnhub"

    var id: String { rawValue }

    var requiresAPIKey: Bool {
        switch self {
        case .metals, .official, .coinbase, .kraken: return false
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

extension MarketSymbol {
    var streams: Bool { provider == .coinbase || provider == .kraken }
    var isCrypto: Bool { assetClass == .crypto || assetClass == .altcoin }
    var sampled: Bool { provider == .metals }
    var daily: Bool { provider == .official }
    var source: String { daily ? exchange : provider.rawValue }
    var base: String {
        guard streams else { return ticker }
        return String(providerSymbol.prefix { $0 != "/" && $0 != "-" })
    }
    var krakenPair: String {
        (["BTC":"XBT", "DOGE":"XDG"][base] ?? base) + quoteCurrency
    }
    var krakenResultKey: String {
        if assetClass == .forex {
            return ["EURUSD":"ZEURZUSD","GBPUSD":"ZGBPZUSD","USDCAD":"ZUSDZCAD","USDJPY":"ZUSDZJPY"][krakenPair] ?? krakenPair
        }
        guard quoteCurrency == "USD" else { return krakenPair }
        return ["BTC":"XXBTZUSD","ETH":"XETHZUSD","XRP":"XXRPZUSD","LTC":"XLTCZUSD"][base] ?? krakenPair
    }

    var alternate: MarketSymbol? {
        guard isCrypto else { return nil }
        return SymbolCatalog.crypto.first {
            $0.base == base && $0.quoteCurrency == quoteCurrency && $0.provider != provider
        }
    }

    var routes: [MarketSymbol] { [self] + (alternate.map { [$0] } ?? []) }
    func supports(_ tf: Timeframe) -> Bool { sampled ? [.m1,.m5,.m15,.m30,.h1,.h4,.d1].contains(tf) : daily ? [.d1,.w1,.M1].contains(tf) : streams || (tf != .s1 && tf != .m3) }
}

enum SymbolCatalog {
    // Exchange tickers are transport identifiers. A USDT price never substitutes for USD.
    static let assets: [(String,String,Int)] = [
        ("BTC","Bitcoin",2), ("ETH","Ethereum",2), ("SOL","Solana",3), ("BNB","BNB",2),
        ("XRP","XRP",5), ("ADA","Cardano",5), ("AVAX","Avalanche",3), ("LINK","Chainlink",4),
        ("DOT","Polkadot",4), ("DOGE","Dogecoin",6), ("LTC","Litecoin",2), ("BCH","Bitcoin Cash",2),
        ("UNI","Uniswap",4), ("AAVE","Aave",2), ("ATOM","Cosmos",4), ("NEAR","NEAR Protocol",4),
        ("SUI","Sui",5)
    ]
    private static func markets(_ venue: DataProviderID, _ quote: String) -> [MarketSymbol] {
        let list = quote == "USDT" ? Array(assets.prefix(9)) : assets
        return list.compactMap { base, name, digits in
            if venue == .coinbase && quote == "USDT" && base == "BNB" { return nil }
            return MarketSymbol(ticker:base + (venue == .kraken ? "/" : "-") + quote,
                displayName:name, exchange:venue.rawValue.uppercased(),
                assetClass:["BTC","ETH","SOL","BNB"].contains(base) ? .crypto : .altcoin,
                quoteCurrency:quote, provider:venue, pricePrecision:digits)
        }
    }
    static let usd = markets(.coinbase, "USD")
    static let usdt = markets(.kraken, "USDT")
    static let crypto = usd + usdt + markets(.kraken, "USD") + markets(.coinbase, "USDT")
    static let fx: [MarketSymbol] = ["EUR/USD","GBP/USD","USD/JPY","USD/CHF","AUD/USD","USD/CAD","EUR/GBP","EUR/JPY","EUR/CHF","EUR/CAD","AUD/JPY","EUR/AUD"].map {
        MarketSymbol(ticker:$0,displayName:"Kraken spot FX",exchange:"KRAKEN",assetClass:.forex,quoteCurrency:String($0.suffix(3)),provider:.kraken,pricePrecision:$0.hasSuffix("JPY") ? 3:5)
    }
    static let streamed = crypto + fx
    static let global: [MarketSymbol] = [
        ("DXY","US Dollar Index","ICE",AssetClass.currencyIndex,"points"),
        ("RUT","Russell 2000","INDEX",.index,"USD"),
        ("UKX","FTSE 100","London",.index,"GBP"),
        ("DAX","DAX","Frankfurt",.index,"EUR"),
        ("CAC","CAC 40","Paris",.index,"EUR"),
        ("N225","Nikkei 225","Tokyo",.index,"JPY"),
        ("HSI","Hang Seng","Hong Kong",.index,"HKD"),
        ("BRENT/USD","Brent crude oil","COMMODITY",.commodity,"USD"),
        ("XNG/USD","Natural gas","COMMODITY",.commodity,"USD"),
        ("TSM","Taiwan Semiconductor ADR","NYSE",.stock,"USD"),
        ("TM","Toyota Motor ADR","NYSE",.stock,"USD"),
        ("ASML","ASML Holding","NASDAQ",.stock,"USD"),
        ("SAP","SAP ADR","NYSE",.stock,"USD"),
        ("IWM","iShares Russell 2000 ETF","NYSE",.etf,"USD"),
        ("TLT","iShares 20+ Year Treasury Bond ETF","NASDAQ",.etf,"USD"),
        ("VTI","Vanguard Total Stock Market ETF","NYSE",.etf,"USD")
    ].map { MarketSymbol(ticker:$0.0,displayName:$0.1,exchange:$0.2,assetClass:$0.3,quoteCurrency:$0.4,provider:.twelveData) }
    static let observations: [MarketSymbol] = [
        ("CEER","Canadian effective exchange rate · broad","CEER_BROADN"),
        ("CEER-M","Canadian effective exchange rate · major currencies","CEER_MCN"),
        ("CA10Y","Canada benchmark bond yield","BD.CDN.10YR.DQ.YLD"),
        ("US2Y","US Treasury par yield · 2 years","BC_2YEAR"),
        ("US5Y","US Treasury par yield · 5 years","BC_5YEAR"),
        ("US10Y","US Treasury par yield · 10 years","BC_10YEAR"),
        ("US30Y","US Treasury par yield · 30 years","BC_30YEAR")
    ].map { row in
        let index = row.0.hasPrefix("CEER")
        return MarketSymbol(ticker:row.0,displayName:row.1,exchange:row.0.hasPrefix("US") ? "US Treasury":"Bank of Canada",assetClass:index ? .currencyIndex:.bond,quoteCurrency:index ? "points":"%",provider:.official,providerSymbol:row.2,pricePrecision:3)
    }
    static let metals = [
        MarketSymbol(ticker:"XAU/USD",displayName:"Gold · sampled USD quotes",exchange:"Gold API",assetClass:.commodity,provider:.metals,providerSymbol:"XAU"),
        MarketSymbol(ticker:"XAG/USD",displayName:"Silver · sampled USD quotes",exchange:"Gold API",assetClass:.commodity,provider:.metals,providerSymbol:"XAG",pricePrecision:3)
    ]
    static let defaults = usd + usdt + fx + observations + metals + traditional + global
    static let searchable = streamed + observations + metals + traditional + global
    static let traditional: [MarketSymbol] = [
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
        MarketSymbol(ticker: "USD/JPY", displayName: "US Dollar / Yen", exchange: "FX", assetClass: .forex, quoteCurrency: "JPY", provider: .twelveData, pricePrecision: 3),
        // Commodities
        MarketSymbol(ticker: "XAU/USD", displayName: "Gold Spot", exchange: "COMMODITY", assetClass: .commodity, provider: .twelveData, pricePrecision: 2),
        MarketSymbol(ticker: "XAG/USD", displayName: "Silver Spot", exchange: "COMMODITY", assetClass: .commodity, provider: .twelveData, pricePrecision: 3),
        MarketSymbol(ticker: "WTI/USD", displayName: "WTI Crude Oil", exchange: "COMMODITY", assetClass: .commodity, provider: .twelveData, pricePrecision: 2)
    ]

    private static let byID = Dictionary(uniqueKeysWithValues:searchable.map { ($0.id,$0) })

    static func symbol(forID id: String) -> MarketSymbol? {
        if id.hasPrefix("Binance:BINANCE:") {
            return usdt.first { "Binance:BINANCE:" + $0.base + "USDT" == id }
        }
        return byID[id]
    }

    static func migrated(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return ids.map { symbol(forID:$0)?.id ?? $0 }.filter { seen.insert($0).inserted }
    }
}
