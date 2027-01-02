import Foundation

extension MarketQuote {
    var venue: String { SymbolCatalog.symbol(forID:symbolID)?.exchange ?? "" }

    var period: String {
        switch SymbolCatalog.symbol(forID:symbolID)?.provider {
        case .metals: return "Prev sample"
        case .kraken: return "UTC day"
        case .coinbase: return "24h"
        default: return "Prev close"
        }
    }

    var sourceLabel: String {
        guard let s = SymbolCatalog.symbol(forID:symbolID), !s.isCrypto else { return venue + " · " + period + " · " + freshness.badgeText }
        if s.sampled { return "Gold API · USD · "+(freshness == .cached || -timestamp.timeIntervalSinceNow > 120 ? "STALE":"vs prior sample") }
        let stale = freshness == .cached || (!s.streams && -timestamp.timeIntervalSinceNow > (s.daily ? 4*86400 : 1800))
        return s.source+" · "+s.quoteCurrency+" · "+(stale ? "STALE":freshness.badgeText)
    }

    func updating(price: Double, time: Date, now: Date = Date()) -> MarketQuote {
        MarketQuote(symbolID:symbolID,price:price,open:open,high:max(high,price),low:min(low,price),
                    previousClose:previousClose,volume:volume,timestamp:time,
                    freshness:abs(time.timeIntervalSince(now)) < 60 ? .realTime : .cached)
    }

    func cached() -> MarketQuote {
        MarketQuote(symbolID:symbolID,price:price,open:open,high:high,low:low,
                    previousClose:previousClose,volume:volume,timestamp:timestamp,freshness:.cached)
    }
}

/// Two bulk REST requests seed the entire board. Receipt time is never a trade timestamp.
enum QuoteSnapshots {
    static func fetch(_ venue: DataProviderID) async throws -> [MarketQuote] {
        let symbols = SymbolCatalog.streamed.filter { $0.provider == venue }
        let pairs = symbols.map(\.krakenPair).joined(separator:",")
        let endpoint = venue == .coinbase ? "https://api.exchange.coinbase.com/products/stats" :
            "https://api.kraken.com/0/public/Ticker?pair=" + pairs
        guard let url = URL(string:endpoint) else { throw NetworkError.invalidURL }
        let data = try await HTTPClient.shared.getData(url:url,headers:["User-Agent":"ApexTrade/1"])
        let quotes = try parse(data,venue:venue,now:Date())
        guard !quotes.isEmpty else { throw NetworkError.noData }
        return quotes
    }

    static func parse(_ data: Data, venue: DataProviderID, now: Date) throws -> [MarketQuote] {
        guard let root = try JSONSerialization.jsonObject(with:data) as? [String:Any] else { throw NetworkError.noData }
        if venue == .kraken && (root["error"] as? [String])?.isEmpty != true { throw NetworkError.noData }
        let result = root["result"] as? [String:Any] ?? [:]
        return SymbolCatalog.streamed.filter { $0.provider == venue }.compactMap { symbol in
            if venue == .kraken {
                guard let row = result[symbol.krakenResultKey] as? [String:Any] else { return nil }
                return kraken(row,symbol,now)
            }
            guard let product = root[symbol.providerSymbol] as? [String:Any],
                  let row = product["stats_24hour"] as? [String:Any] else { return nil }
            return snapshot(symbol,now,row["last"],row["open"],row["high"],row["low"],row["volume"])
        }
    }

    static func kraken(_ row: [String:Any], _ symbol: MarketSymbol, _ now: Date) -> MarketQuote? {
        // Index zero is today's range/volume, consistent with Kraken's UTC daily open.
        func first(_ key: String) -> Any? { (row[key] as? [Any])?.first }
        return snapshot(symbol,now,first("c"),row["o"],first("h"),first("l"),first("v"))
    }

    private static func snapshot(_ symbol: MarketSymbol, _ now: Date, _ last: Any?, _ open: Any?,
                                 _ high: Any?, _ low: Any?, _ volume: Any?) -> MarketQuote? {
        guard let p = number(last), let o = number(open), let h = number(high),
              let l = number(low), let v = number(volume),
              [p,o,h,l,v].allSatisfy({ $0.isFinite }), min(p,o,l) > 0, h >= l, v >= 0 else { return nil }
        return MarketQuote(symbolID:symbol.id,price:p,open:o,high:h,low:l,previousClose:o,
                           volume:v,timestamp:now,freshness:.snapshot)
    }
}

struct QuoteBoard {
    private var snapshots: [String:MarketQuote] = [:]
    private var lastTrades: [String:TradePrint] = [:]

    mutating func seed(_ quotes: [MarketQuote]) {
        for q in quotes where q.timestamp >= (snapshots[q.symbolID]?.timestamp ?? .distantPast) {
            snapshots[q.symbolID] = q
        }
    }

    mutating func merge(_ trades: [String:TradePrint]) {
        for (id,trade) in trades where trade.time >= (lastTrades[id]?.time ?? .distantPast) {
            lastTrades[id] = trade
        }
    }

    // If statistics are unavailable, still show real executions without inventing a reference price.
    func pricesOnly(connected: Set<DataProviderID>, now: Date) -> [String:Double] {
        var prices: [String:Double] = [:]
        for (id,t) in lastTrades where snapshots[id] == nil && abs(t.time.timeIntervalSince(now)) < 60 {
            if let venue = SymbolCatalog.symbol(forID:id)?.provider, connected.contains(venue) {
                prices[id] = t.price
            }
        }
        return prices
    }

    func values(connected: Set<DataProviderID>, now: Date) -> [String:MarketQuote] {
        var out: [String:MarketQuote] = [:]
        for (id,q) in snapshots {
            let tick = lastTrades[id]
            if let t = tick, abs(now.timeIntervalSince(t.time)) < 60,
               let venue = SymbolCatalog.symbol(forID:id)?.provider, connected.contains(venue) {
                // Bulk stats have no execution timestamp. A recent trade is more precise.
                out[id] = q.updating(price:t.price,time:t.time,now:now)
            } else if let t = tick, t.time > q.timestamp {
                out[id] = q.updating(price:t.price,time:t.time,now:now).cached()
            } else {
                out[id] = now.timeIntervalSince(q.timestamp) < 75 ? q : q.cached()
            }
        }
        return out
    }

    static func display(_ symbol: MarketSymbol, quotes: [String:MarketQuote],
                        connected: Set<DataProviderID> = []) -> MarketQuote? {
        let original = quotes[symbol.id]
        let lost = !connected.contains(symbol.provider) && original?.freshness != .realTime
        guard symbol.isCrypto,
              let other = symbol.alternate, let q = quotes[other.id], q.freshness != .cached else { return original }
        if original == nil || original?.freshness == .cached || (lost && q.freshness == .realTime) { return q }
        return original
    }
}
