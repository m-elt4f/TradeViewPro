import Foundation

extension IndicatorOutput {
    var primary: [IndicatorSeriesPoint]? {
        for name in ["main","macd","k","adx","middle","upper","tenkan","supertrend"] {
            if let line = series[name] { return line }
        }
        return nil
    }
}

enum MarketMetrics {
    static let names = ["PRICE","CHANGE_PCT","VOLUME","RSI","MACD","TREND","ATR_PCT","SUPPORT","RESISTANCE","BREAKOUT"]
    static func values(_ candles: [Candle]) -> [String:Double] {
        guard let bar = candles.last else { return [:] }
        var out = ["PRICE":bar.close,"VOLUME":bar.volume]
        let closes = candles.map(\.close)
        if candles.count >= 2 {
            let last = candles[candles.count-2].close
            if last != 0 { out["CHANGE_PCT"] = (bar.close/last-1)*100 }
        }
        out["RSI"] = TechnicalIndicators.rsi(closes).last ?? nil
        out["MACD"] = TechnicalIndicators.macd(closes).histogram.last ?? nil
        if let atr = TechnicalIndicators.atr(candles).last ?? nil, bar.close > 0 { out["ATR_PCT"] = atr/bar.close*100 }
        if let mean = TechnicalIndicators.ema(closes,period:20).last ?? nil { out["TREND"] = bar.close > mean ? 1 : -1 }
        if candles.count >= 21 {
            let recent = candles.dropLast().suffix(20)
            let low = recent.map(\.low).min()!, high = recent.map(\.high).max()!
            out["SUPPORT"] = low; out["RESISTANCE"] = high
            out["BREAKOUT"] = bar.close > high ? 1 : (bar.close < low ? -1 : 0)
        }
        return out
    }

    static func normalize(_ input: String) -> String {
        input.uppercased().replacingOccurrences(of:"ALERT ME WHEN ",with:"")
            .replacingOccurrences(of:" IS ",with:" ").replacingOccurrences(of:" ABOVE ",with:" > ")
            .replacingOccurrences(of:" BELOW ",with:" < ").trimmingCharacters(in:.whitespacesAndNewlines)
    }

    static func matches(_ expression: String, _ metrics: [String:Double], syntaxOnly: Bool = false) -> Bool {
        let groups = normalize(expression).components(separatedBy:" OR ")
        var result = false
        for group in groups {
            var pass = true
            for clause in group.components(separatedBy:" AND ") {
                let tokens = clause.split(separator:" ").map(String.init)
                guard tokens.count == 3, names.contains(tokens[0]), [">","<",">=","<="].contains(tokens[1]),
                      names.contains(tokens[2]) || Double(tokens[2])?.isFinite == true else { return false }
                guard let a = metrics[tokens[0]], let b = metrics[tokens[2]] ?? Double(tokens[2]) else { pass = false; continue }
                switch tokens[1] {
                case ">": pass = pass && a > b
                case "<": pass = pass && a < b
                case ">=": pass = pass && a >= b
                default: pass = pass && a <= b
                }
            }
            result = result || pass
        }
        return syntaxOnly || result
    }
}
