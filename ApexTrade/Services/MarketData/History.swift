import Foundation

enum History {
    static func merge(_ old: [Candle], _ incoming: [Candle]) -> [Candle] {
        var rows: [Date: Candle] = [:]
        let cutoff = Date().addingTimeInterval(60)
        for c in [old,incoming].joined() where c.timestamp.timeIntervalSince1970 >= 0 &&
            c.timestamp <= cutoff &&
            [c.open,c.close,c.high,c.low,c.volume].allSatisfy({ $0.isFinite }) &&
            c.low > 0 && c.volume >= 0 && c.low <= min(c.open,c.close) && c.high >= max(c.open,c.close) {
            rows[c.timestamp] = c
        }
        return Array(rows.values.sorted { $0.timestamp < $1.timestamp }.suffix(40_000))
    }

    static func bucket(_ date: Date, _ tf: Timeframe) -> Date {
        if tf == .M1 || tf == .w1 {
            var calendar = Calendar(identifier: .iso8601)
            calendar.timeZone = TimeZone(secondsFromGMT: 0)!
            return calendar.dateInterval(of: tf == .M1 ? .month : .weekOfYear, for: date)?.start ?? date
        }
        return Date(timeIntervalSince1970: floor(date.timeIntervalSince1970 / tf.seconds) * tf.seconds)
    }

    static func aggregate(_ source: [Candle], _ tf: Timeframe) -> [Candle] {
        var out: [Candle] = []
        for c in source {
            let time = bucket(c.timestamp, tf)
            if let last = out.last, last.timestamp == time {
                out[out.count - 1] = Candle(timestamp: time, open: last.open, high: max(last.high,c.high),
                                            low: min(last.low,c.low), close: c.close, volume: last.volume + c.volume)
            } else {
                out.append(Candle(timestamp: time, open: c.open, high: c.high, low: c.low, close: c.close, volume: c.volume))
            }
        }
        return out
    }

    // Derive one-second bars only from actual executions. Do not insert empty seconds.
    static func seconds(_ rows: [TradePrint]) -> [Candle] {
        var series: [Candle] = []
        var seen = Set<Int64>()
        for trade in rows.sorted(by: { $0.time == $1.time ? $0.id < $1.id : $0.time < $1.time })
            where seen.insert(trade.id).inserted {
            apply(trade,to:&series,timeframe:.s1)
        }
        return series
    }

    static func apply(_ trade: TradePrint, to series: inout [Candle], timeframe: Timeframe) {
        guard trade.price.isFinite, trade.price > 0, trade.size.isFinite, trade.size > 0,
              trade.time.timeIntervalSince1970 >= 0, trade.time.timeIntervalSinceNow <= 10 else { return }
        let t = bucket(trade.time, timeframe)
        if let last = series.last {
            if t < last.timestamp { return }
            if t == last.timestamp {
                series[series.count-1] = Candle(timestamp: t, open: last.open, high: max(last.high,trade.price),
                    low: min(last.low,trade.price), close: trade.price, volume: last.volume + trade.size)
                return
            }
        }
        series.append(Candle(timestamp: t, open: trade.price, high: trade.price, low: trade.price,
                             close: trade.price, volume: trade.size))
        if series.count > 40_000 { series.removeFirst(series.count - 40_000) }
    }
}

struct KrakenProvider: MarketDataProvider {
    let providerID: DataProviderID = .kraken
    let freshness: DataFreshness = .realTime

    func fetchCandles(symbol: MarketSymbol, timeframe: Timeframe, limit: Int) async throws -> [Candle] {
        if timeframe == .s1 {
            guard let rows = try await Self.request("Trades",symbol) as? [[Any]] else { throw NetworkError.noData }
            return History.seconds(rows.compactMap { row -> TradePrint? in
                guard row.count >= 7, let price = number(row[0]), let size = number(row[1]),
                      let time = number(row[2]), let id = row[6] as? Int64 else { return nil }
                return TradePrint(id:id,time:Date(timeIntervalSince1970:time),price:price,size:size,buy:row[3] as? String == "b")
            })
        }
        let step = [1440,240,60,30,15,5,1].first { Int(timeframe.seconds / 60) % $0 == 0 } ?? 1
        let data = try await Self.request("OHLC", symbol, "&interval=\(step)")
        guard let rows = data as? [[Any]] else { throw NetworkError.noData }
        let candles = rows.compactMap { r -> Candle? in
            guard r.count >= 7, let time = r[0] as? Double, let open = number(r[1]), let high = number(r[2]),
                  let low = number(r[3]), let close = number(r[4]), let vol = number(r[6]) else { return nil }
            return Candle(timestamp: Date(timeIntervalSince1970: time), open: open, high: high, low: low, close: close, volume: vol)
        }
        return History.aggregate(History.merge([], candles), timeframe)
    }

    func fetchQuote(symbol: MarketSymbol) async throws -> MarketQuote {
        guard let row = try await Self.request("Ticker", symbol) as? [String:Any],
              let snapshot = QuoteSnapshots.kraken(row, symbol, Date()),
              let trades = try await Self.request("Trades",symbol,"&count=1") as? [[Any]],
              let trade = trades.last, trade.count >= 3, let timestamp = number(trade[2]),
              let price = number(trade[0]), price.isFinite, price > 0 else { throw NetworkError.noData }
        return snapshot.updating(price:price,time:Date(timeIntervalSince1970:timestamp))
    }

    static func request(_ path: String, _ symbol: MarketSymbol, _ options: String = "") async throws -> Any {
        let pair = symbol.krakenPair
        guard let url = URL(string: "https://api.kraken.com/0/public/\(path)?pair=\(pair)\(options)") else { throw NetworkError.invalidURL }
        let data = try await HTTPClient.shared.getData(url: url)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String:Any],
              (obj["error"] as? [String])?.isEmpty == true,
              let result = obj["result"] as? [String:Any], let row = result[symbol.krakenResultKey] else { throw NetworkError.noData }
        return row
    }
}

func number(_ value: Any?) -> Double? {
    if let value = value as? NSNumber, CFGetTypeID(value) == CFBooleanGetTypeID() { return nil }
    if let text = value as? String { return Double(text) }
    return value as? Double
}
