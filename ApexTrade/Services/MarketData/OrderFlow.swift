import Foundation

struct Profile {
    struct Bin: Identifiable {
        let id: Int
        let price: Double
        var volume = 0.0
        var periods = 0
    }
    var rows: [Bin] = []
    var point = 0, upper = 0, lower = 0
    init(_ bars: [Candle], count: Int = 24, tpo: Bool = false) {
        guard let lo = bars.map(\.low).min(), let hi = bars.map(\.high).max(), count > 0 else { return }
        let step = max((hi-lo)/Double(count),1e-12)
        rows = (0..<count).map { Bin(id:$0,price:lo+(Double($0)+0.5)*step) }
        for bar in bars {
            let a = min(count-1,max(0,Int((bar.low-lo)/step)))
            let b = min(count-1,max(a,Int((bar.high-lo)/step)))
            for i in a...b {
                rows[i].volume += bar.volume/Double(b-a+1)
                rows[i].periods += 1
            }
        }
        let weights = rows.map { tpo ? Double($0.periods) : $0.volume }
        point = weights.indices.max { weights[$0] < weights[$1] } ?? 0
        upper = point; lower = point
        var total = weights[point]
        let target = weights.reduce(0,+)*0.7
        while total < target && (lower > 0 || upper < count-1) {
            if upper == count-1 || (lower > 0 && weights[lower-1] > weights[upper+1]) {
                lower -= 1; total += weights[lower]
            } else {
                upper += 1; total += weights[upper]
            }
        }
    }
}

struct PriceLevel: Identifiable, Sendable {
    var id: Double { price }
    let price: Double
    var buy = 0.0
    var sell = 0.0
    var delta: Double { buy-sell }
    var imbalance: Double { buy+sell == 0 ? 0 : delta/(buy+sell)*100 }

    static func footprint(_ tape: [TradePrint], step: Double) -> [PriceLevel] {
        var prices: [Double:PriceLevel] = [:]
        guard step > 0 else { return [] }
        for item in tape {
            let p = floor(item.price / step) * step
            if item.buy { prices[p,default:PriceLevel(price:p)].buy += item.size }
            else { prices[p,default:PriceLevel(price:p)].sell += item.size }
        }
        return prices.values.sorted { $0.price > $1.price }
    }
}

actor Book {
    private var bids: [Double:Double] = [:], asks: [Double:Double] = [:]
    private var updated = Date.distantPast

    func stream(_ symbol: MarketSymbol) async {
        let pair = symbol.providerSymbol
        switch symbol.provider {
        case .coinbase:
            let subscription = #"{"type":"subscribe","product_ids":["\#(pair)"],"channels":["level2_batch"]}"#
            await WebSocketClient.run(url:URL(string:"wss://ws-feed.exchange.coinbase.com")!,subscribe:subscription) { data in
                await self.consume(data)
            }
        case .binance:
            guard let url = URL(string:"wss://stream.binance.com:9443/ws/\(pair.lowercased())@depth20") else { return }
            await WebSocketClient.run(url:url,subscribe:nil) { data in await self.consume(data) }
        case .kraken:
            while !Task.isCancelled {
                if let result = try? await KrakenProvider.request("Depth",symbol,"&count=25") as? [String:Any] {
                    snapshot(result)
                }
                try? await Task.sleep(for:.seconds(5))
            }
        default: return
        }
    }

    func consume(_ data: Data) {
        guard let obj = try? JSONSerialization.jsonObject(with:data) as? [String:Any] else { return }
        if let changes = obj["changes"] as? [[String]] {
            for row in changes where row.count >= 3 {
                guard let p = Double(row[1]), let size = Double(row[2]), p.isFinite, size.isFinite else { continue }
                if row[0] == "buy" { bids[p] = size > 0 ? size : nil }
                else { asks[p] = size > 0 ? size : nil }
            }
            updated = Date()
        } else { snapshot(obj) }
    }
    private func snapshot(_ obj: [String:Any]) {
        guard let b = obj["bids"] as? [[Any]], let a = obj["asks"] as? [[Any]] else { return }
        func parse(_ rows: [[Any]]) -> [Double:Double] {
            var out: [Double:Double] = [:]
            for row in rows where row.count >= 2 {
                if let p = number(row[0]), let q = number(row[1]), p.isFinite, q.isFinite, p > 0, q > 0 { out[p] = q }
            }
            return out
        }
        bids = parse(b); asks = parse(a); updated = Date()
    }

    func levels() -> [PriceLevel] {
        guard abs(updated.timeIntervalSinceNow) < 20 else { return [] }
        let sells = asks.keys.sorted().prefix(10).reversed().map { PriceLevel(price:$0,sell:asks[$0] ?? 0) }
        let buys = bids.keys.sorted(by:>).prefix(10).map { PriceLevel(price:$0,buy:bids[$0] ?? 0) }
        return sells+buys
    }
}
