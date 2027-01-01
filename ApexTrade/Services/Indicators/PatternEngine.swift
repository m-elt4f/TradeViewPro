import Foundation

struct Finding: Identifiable, Sendable {
    let title: String
    let detail: String
    let time: Date
    let price: Double
    var id: String { title }
}

enum PatternEngine {
    /// Confirmed pivots require two complete bars on either side. All tolerances are local heuristics.
    static func detect(_ input: [Candle]) -> [Finding] {
        let bars = Array(input.suffix(160))
        guard bars.count >= 25, let last = bars.last else { return [] }
        let n = bars.count-1, previous = bars[n-1]
        let recent = bars.dropLast().suffix(20)
        let floor = recent.map(\.low).min()!, ceiling = recent.map(\.high).max()!
        let tolerance = max(last.close*0.002, recent.map(\.range).reduce(0,+)/40)
        var result: [Finding] = []
        func add(_ title: String, _ detail: String, _ i: Int? = nil, _ amount: Double? = nil) {
            let bar = bars[i ?? n]
            result.append(Finding(title:title,detail:detail,time:bar.timestamp,price:amount ?? bar.close))
        }
        if last.close > ceiling { add("Breakout","Close above all 20 preceding highs.") }
        if last.close < floor { add("Breakdown","Close below all 20 preceding lows.") }
        if last.low > bars[n-2].high || last.high < bars[n-2].low {
            add("Fair value gap","The latest range does not overlap the range two bars earlier.")
        }
        if abs(last.close-last.open) > 3*tolerance && last.isBullish != previous.isBullish &&
            (last.close > previous.high || last.close < previous.low) {
            add("Order block candidate","Last opposite candle before a body larger than three tolerances closed beyond its range.",n-1)
        }
        let body = abs(last.close-last.open), top = last.high-max(last.open,last.close), bottom = min(last.open,last.close)-last.low
        if body <= last.range*0.1 { add("Doji","Body occupies at most 10% of the candle range.") }
        if body > 0 && bottom >= 2*body && top <= body/2 { add("Hammer shape","Lower wick at least twice the body, upper wick at most half.") }
        if body > 0 && top >= 2*body && bottom <= body/2 { add("Shooting star shape","Upper wick at least twice the body, lower wick at most half.") }
        if previous.isBullish != last.isBullish && max(last.open,last.close) >= max(previous.open,previous.close) &&
            min(last.open,last.close) <= min(previous.open,previous.close) {
            add(last.isBullish ? "Bullish engulfing" : "Bearish engulfing","Current body contains the prior opposite body.")
        }
        var highs: [Int] = [], lows: [Int] = []
        for i in 2..<(n-1) {
            let window = bars[(i-2)...(i+2)]
            if bars[i].high == window.map(\.high).max() && bars[i].high > bars[i-1].high { highs.append(i) }
            if bars[i].low == window.map(\.low).min() && bars[i].low < bars[i-1].low { lows.append(i) }
        }
        let rsi = TechnicalIndicators.rsi(bars.map(\.close))
        for high in [true,false] {
            let indices = high ? highs : lows
            guard indices.count >= 2 else { continue }
            func level(_ index: Int) -> Double { high ? bars[index].high : bars[index].low }
            let right = indices.last!, left = indices[indices.count-2]
            let change = level(right)-level(left)
            if abs(change) <= tolerance {
                let triple = indices.count >= 3 && abs(level(indices[indices.count-3])-level(right)) <= tolerance
                let title = (triple ? "Triple " : "Double ") + (high ? "top" : "bottom")
                add(title,"Recent swing extremes agree within one tolerance. Potential liquidity zone, no confirmation of resting orders.",right,level(right))
            }
            if let a = rsi[left], let b = rsi[right], high ? change > 0 && b < a : change < 0 && b > a {
                add(high ? "Bearish divergence" : "Bullish divergence","RSI(14) moved against an extension of the latest two pivots.",right,level(right))
            }
            if indices.count >= 3 {
                let first = indices[indices.count-3]
                if abs(level(first)-level(right)) <= tolerance &&
                    (high ? level(left) > max(level(first),level(right))+tolerance : level(left) < min(level(first),level(right))-tolerance) {
                    add(high ? "Head and shoulders" : "Inverse head and shoulders","Three pivots with aligned shoulders and a middle extreme beyond both by a tolerance. Neckline break unconfirmed.",left,level(left))
                }
            }
        }
        if highs.count >= 2 && lows.count >= 2 {
            let h0 = highs[highs.count-2], h1 = highs.last!, l0 = lows[lows.count-2], l1 = lows.last!
            let dh = bars[h1].high-bars[h0].high, dl = bars[l1].low-bars[l0].low
            let up = dh > 0 && dl > 0, down = dh < 0 && dl < 0
            let structure = (dh > 0 ? "Higher high" : "Lower or equal high") + " · " + (dl > 0 ? "higher low" : "lower or equal low")
            add(up ? "Uptrend" : down ? "Downtrend" : "Mixed structure",structure + " across the latest two confirmed swing pairs.",max(h1,l1))
            let narrowing = dh/Double(h1-h0) < dl/Double(l1-l0)
            if abs(dh) <= tolerance && dl > tolerance { add("Ascending triangle","Two flat highs within tolerance and lows rising beyond tolerance.") }
            if abs(dl) <= tolerance && dh < -tolerance { add("Descending triangle","Two flat lows within tolerance and highs falling beyond tolerance.") }
            if dh < -tolerance && dl > tolerance { add("Symmetrical triangle","Lower highs and higher lows exceed the tolerance.") }
            if (up || down) && narrowing {
                add(up ? "Rising wedge" : "Falling wedge","Both boundaries move together and the lower pivot slope exceeds the upper.")
            }
            let impulse = bars[n-10].close-bars[n-20].close
            if abs(impulse) > tolerance*6 && min(h0,l0) >= n-10 {
                if dh < 0 && dl > 0 { add("Pennant","Converging pivots within ten bars after a ten-bar move above six tolerances.") }
                if (up && impulse < 0) || (down && impulse > 0) { add("Flag","Both boundaries retrace a ten-bar move above six tolerances.") }
            }
        }
        add("Support","Lowest low over 20 prior bars.",n,floor)
        add("Resistance","Highest high over 20 prior bars.",n,ceiling)
        return result
    }
}
