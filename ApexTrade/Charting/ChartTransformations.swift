import Foundation

/// Candle transformation utilities: Heikin Ashi, Renko bricks, and timeframe aggregation (e.g. 15m -> 45m).
enum ChartTransformations {

    static func heikinAshi(_ candles: [Candle]) -> [Candle] {
        guard !candles.isEmpty else { return [] }
        var result: [Candle] = []
        result.reserveCapacity(candles.count)

        for i in 0..<candles.count {
            let c = candles[i]
            let haClose = (c.open + c.high + c.low + c.close) / 4.0
            let haOpen: Double
            if i == 0 {
                haOpen = (c.open + c.close) / 2.0
            } else {
                let prev = result[i - 1]
                haOpen = (prev.open + prev.close) / 2.0
            }
            let haHigh = max(c.high, max(haOpen, haClose))
            let haLow = min(c.low, min(haOpen, haClose))
            result.append(Candle(timestamp: c.timestamp, open: haOpen, high: haHigh, low: haLow, close: haClose, volume: c.volume))
        }
        return result
    }

    static func renko(_ candles: [Candle], brickSize: Double? = nil) -> [Candle] {
        guard candles.count >= 2 else { return candles }
        let resolvedBrickSize: Double
        if let brickSize, brickSize > 0 {
            resolvedBrickSize = brickSize
        } else {
            // Auto brick size using 14-period ATR (fallback to 0.5% of price)
            let atrVals = TechnicalIndicators.atr(candles, period: min(14, candles.count - 1))
            if let lastATR = atrVals.compactMap({ $0 }).last, lastATR > 0 {
                resolvedBrickSize = lastATR
            } else {
                resolvedBrickSize = max(candles[0].close * 0.005, 0.0001)
            }
        }

        var bricks: [Candle] = []
        var anchor = candles[0].close
        var seqOffset: TimeInterval = 0

        for c in candles.dropFirst() {
            var diff = c.close - anchor
            while abs(diff) >= resolvedBrickSize {
                let isUp = diff > 0
                let open = anchor
                let close = anchor + (isUp ? resolvedBrickSize : -resolvedBrickSize)
                let timestamp = c.timestamp.addingTimeInterval(seqOffset)
                bricks.append(Candle(
                    timestamp: timestamp,
                    open: open,
                    high: max(open, close),
                    low: min(open, close),
                    close: close,
                    volume: c.volume
                ))
                anchor = close
                diff = c.close - anchor
                seqOffset += 0.001
            }
        }
        return bricks.isEmpty ? candles : bricks
    }

    /// Aggregates smaller timeframe candles into larger intervals (e.g., 15m -> 45m, 1h -> 4h).
    static func aggregate(_ candles: [Candle], targetIntervalSeconds: TimeInterval) -> [Candle] {
        guard !candles.isEmpty, targetIntervalSeconds > 0 else { return candles }
        var grouped: [TimeInterval: [Candle]] = [:]
        for c in candles {
            let t = c.timestamp.timeIntervalSince1970
            let bucket = floor(t / targetIntervalSeconds) * targetIntervalSeconds
            grouped[bucket, default: []].append(c)
        }
        return grouped.keys.sorted().compactMap { bucket in
            guard let group = grouped[bucket]?.sorted(by: { $0.timestamp < $1.timestamp }),
                  let first = group.first, let last = group.last else { return nil }
            let high = group.map(\.high).max() ?? first.high
            let low = group.map(\.low).min() ?? first.low
            let volume = group.reduce(0) { $0 + $1.volume }
            return Candle(
                timestamp: Date(timeIntervalSince1970: bucket),
                open: first.open,
                high: high,
                low: low,
                close: last.close,
                volume: volume
            )
        }
    }
}
