import Foundation

/// The free endpoint publishes snapshots only. Keep an independent local
/// history of observed prices without inferring volume or missed ticks.
actor MetalFeed: MarketDataProvider {
    static let shared = MetalFeed()
    let providerID = DataProviderID.metals
    let freshness = DataFreshness.snapshot
    private var samples = [String:[Candle]]()
    private var requests = [String:Date]()
    struct Snapshot: Decodable {
        let symbol, currency, updatedAt: String
        let price: Double
        func point(_ instrument:MarketSymbol,now:Date) throws -> Candle {
            guard instrument.sampled,symbol == instrument.providerSymbol,currency == "USD",
                  price.isFinite,price > 0,let t = TradePrint.date(updatedAt),
                  t <= now.addingTimeInterval(5) else { throw NetworkError.noData }
            return Candle(timestamp:t,open:price,high:price,low:price,close:price,volume:0)
        }
    }
    private func history(_ s:MarketSymbol) async throws -> [Candle] {
        let key = "metal_observations_"+s.providerSymbol
        if samples[key] == nil {
            let old = await LocalStore.shared.load([Candle].self,key:key,isCache:true) ?? []
            if samples[key] == nil { samples[key] = History.merge([],old) }
        }
        if (requests[key] ?? .distantPast).timeIntervalSinceNow < -25 {
            requests[key] = Date()
            let url = URL(string:"https://api.gold-api.com/price/"+s.providerSymbol)!
            let raw = try await HTTPClient.shared.getJSON(Snapshot.self,url:url)
            let point = try raw.point(s,now:Date())
            if point.timestamp > (samples[key]?.last?.timestamp ?? .distantPast) {
                var next = samples[key] ?? []
                next.append(point)
                samples[key] = Array(next.suffix(5000))
                try? await LocalStore.shared.save(samples[key] ?? [],key:key,isCache:true)
            }
        }
        guard let rows = samples[key],!rows.isEmpty else { throw NetworkError.noData }
        return rows
    }
    func fetchCandles(symbol: MarketSymbol,timeframe: Timeframe,limit: Int) async throws -> [Candle] {
        let rows = try await history(symbol)
        return History.aggregate(rows,timeframe)
    }
    func fetchQuote(symbol: MarketSymbol) async throws -> MarketQuote {
        let rows = try await history(symbol)
        guard let point = rows.last else { throw NetworkError.noData }
        let value = point.close
        return MarketQuote(symbolID:symbol.id,price:value,open:value,high:value,low:value,
            previousClose:rows.dropLast().last?.close ?? 0,volume:0,timestamp:point.timestamp,
            freshness:point.timestamp.timeIntervalSinceNow < -120 ? .cached:.snapshot)
    }
}
