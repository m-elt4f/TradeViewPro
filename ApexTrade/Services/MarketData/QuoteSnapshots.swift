import Foundation

extension MarketQuote {
    var venue: String { SymbolCatalog.symbol(forID:symbolID)?.exchange ?? "" }

    var period: String {
        switch SymbolCatalog.symbol(forID:symbolID)?.provider {
        case .kraken: return "UTC day"
        case .coinbase: return "24h"
        default: return "Prev close"
        }
    }

    var sourceLabel: String { venue + " · " + period + " · " + freshness.badgeText }

    func updating(price: Double, time: Date) -> MarketQuote {
        MarketQuote(symbolID:symbolID,price:price,open:open,high:max(high,price),low:min(low,price),
                    previousClose:previousClose,volume:volume,timestamp:time,
                    freshness:abs(time.timeIntervalSinceNow) < 60 ? .realTime : .cached)
    }

    func cached() -> MarketQuote {
        MarketQuote(symbolID:symbolID,price:price,open:open,high:high,low:low,
                    previousClose:previousClose,volume:volume,timestamp:timestamp,freshness:.cached)
    }
}

/// Two bulk REST requests seed the entire board. Receipt time is never a trade timestamp.
enum QuoteSnapshots {
    static func fetch(_ venue: DataProviderID) async throws -> [MarketQuote] {
        let symbols = SymbolCatalog.crypto.filter { $0.provider == venue }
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
        return SymbolCatalog.crypto.filter { $0.provider == venue }.compactMap { symbol in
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

    func values(connected: Set<DataProviderID>, now: Date) -> [String:MarketQuote] {
        var out: [String:MarketQuote] = [:]
        for (id,q) in snapshots {
            if let t = lastTrades[id], t.time >= q.timestamp, abs(now.timeIntervalSince(t.time)) < 60,
               let venue = SymbolCatalog.symbol(forID:id)?.provider, connected.contains(venue) {
                out[id] = q.updating(price:t.price,time:t.time)
            } else if now.timeIntervalSince(q.timestamp) < 75 {
                out[id] = q
            } else {
                out[id] = q.cached()
            }
        }
        return out
    }

    static func display(_ symbol: MarketSymbol, quotes: [String:MarketQuote]) -> MarketQuote? {
        let original = quotes[symbol.id]
        guard symbol.isCrypto, original == nil || original?.freshness == .cached,
              let other = symbol.alternate, let q = quotes[other.id], q.freshness != .cached else { return original }
        return q
    }
}
