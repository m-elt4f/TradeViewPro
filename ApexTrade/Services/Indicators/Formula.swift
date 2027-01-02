import Foundation

/// Bounded postfix evaluator. No file, network, code execution or access to future bars.
enum Formula {
    typealias Series = [Double?]
    enum Issue: LocalizedError {
        case invalid(String)
        var errorDescription: String? {
            switch self { case .invalid(let reason): return "Formula error • " + reason }
        }
    }
    static func smooth(_ input: Series, _ period: Int, _ method: ([Double],Int) -> Series) -> Series {
        var values = Series(repeating:nil,count:input.count)
        var start = 0
        while start < input.count {
            guard input[start] != nil else { start += 1; continue }
            var end = start+1
            while end < input.count && input[end] != nil { end += 1 }
            let part = input[start..<end].compactMap { $0 }
            values.replaceSubrange(start..<end,with:method(part,period))
            start = end
        }
        return values
    }

    static func evaluate(_ text: String, on bars: [Candle], variables: [String:Series] = [:]) throws -> Series {
        let tokens = text.uppercased().split(whereSeparator:\.isWhitespace).map(String.init)
        guard tokens.count <= 48 else { throw Issue.invalid("48 tokens maximum") }
        var stack: [Series] = []
        for token in tokens {
            guard stack.count <= 10 else { throw Issue.invalid("Too many operands") }
            if let named = variables[token] { stack.append(named); continue }
            switch token {
            case "NOT":
                guard let value = stack.popLast() else { throw Issue.invalid("NOT needs a value") }
                stack.append(value.map { $0.map { $0 > 0 ? 0.0:1.0 } })
            case "O": stack.append(bars.map(\.open))
            case "H": stack.append(bars.map(\.high))
            case "L": stack.append(bars.map(\.low))
            case "C": stack.append(bars.map(\.close))
            case "V": stack.append(bars.map(\.volume))
            case "+","-","*","/",">","<","AND","OR","CROSS","CROSSOVER","CROSSUNDER","==","!=",">=","<=":
                guard let b = stack.popLast(), let a = stack.popLast() else { throw Issue.invalid(token + " needs two values") }
                var result = Series(repeating:nil,count:bars.count)
                for i in bars.indices {
                    guard let x = a[i], let y = b[i] else { continue }
                    let val: Double
                    switch token {
                    case "+": val = x+y
                    case "-": val = x-y
                    case "*": val = x*y
                    case "/": if y == 0 { continue }; val = x/y
                    case ">": val = x > y ? 1 : 0
                    case "<": val = x < y ? 1 : 0
                    case "==": val = x == y ? 1:0
                    case "!=": val = x != y ? 1:0
                    case ">=": val = x >= y ? 1:0
                    case "<=": val = x <= y ? 1:0
                    case "AND": val = x > 0 && y > 0 ? 1 : 0
                    case "OR": val = x > 0 || y > 0 ? 1 : 0
                    default:
                        guard i > 0, let p = a[i-1], let q = b[i-1] else { continue }
                        val = token == "CROSSUNDER" ? (x < y && p >= q ? 1:0) : (x > y && p <= q ? 1:0)
                    }
                    if val.isFinite { result[i] = val }
                }
                stack.append(result)
            default:
                if let number = Double(token), number.isFinite {
                    stack.append(Series(repeating:number,count:bars.count))
                } else {
                    let name = token.prefix(3)
                    guard let n = Int(token.dropFirst(3)), (1...500).contains(n), let input = stack.popLast() else { throw Issue.invalid(token) }
                    switch name {
                    case "SMA": stack.append(smooth(input,n,TechnicalIndicators.sma))
                    case "EMA": stack.append(smooth(input,n,TechnicalIndicators.ema))
                    case "WMA": stack.append(smooth(input,n,TechnicalIndicators.wma))
                    case "RSI": stack.append(smooth(input,n,TechnicalIndicators.rsi))
                    case "LAG": stack.append(Array((Series(repeating:nil,count:n)+input).prefix(bars.count)))
                    default: throw Issue.invalid(token)
                    }
                }
            }
        }
        guard stack.count == 1 else { throw Issue.invalid("Leave one result") }
        return stack[0]
    }
}

extension TechnicalIndicators {
    static func extra(_ config: IndicatorConfig, _ bars: [Candle]) -> IndicatorOutput {
        let p = config.parameters
        let n = min(500,max(2,Int(p["period"] ?? 14)))
        let close = bars.map(\.close), vol = bars.map(\.volume)
        let blank = Formula.Series(repeating:nil,count:bars.count)
        var main = blank, upper = blank, lower = blank
        switch config.type {
        case .custom:
            main = (try? Formula.evaluate(config.formula ?? "C RSI14 EMA5",on:bars)) ?? blank
        case .hma:
            let fast = wma(close,period:n/2), slow = wma(close,period:n)
            for i in bars.indices {
                if let x = fast[i], let y = slow[i] { main[i] = 2*x-y }
            }
            main = Formula.smooth(main,Int(sqrt(Double(n))),wma)
        case .dema, .tema:
            let a = ema(close,period:n)
            let b = Formula.smooth(a,n,ema)
            let c = Formula.smooth(b,n,ema)
            for i in bars.indices {
                guard let x = a[i], let y = b[i] else { continue }
                if config.type == .dema { main[i] = 2*x-y }
                else if let z = c[i] { main[i] = 3*(x-y)+z }
            }
        case .anchored:
            let start = max(0,bars.count-Int(p["lookback"] ?? 100))
            var total = 0.0, units = 0.0
            for i in start..<bars.count {
                total += bars[i].typicalPrice * vol[i]; units += vol[i]
                if units > 0 { main[i] = total/units }
            }
        case .keltner:
            let ranges = atr(bars,period:n)
            main = ema(close,period:n)
            for i in bars.indices {
                if let mid = main[i], let distance = ranges[i] {
                    let width = (p["multiplier"] ?? 2)*distance
                    upper[i] = mid+width; lower[i] = mid-width
                }
            }
        case .donchian, .williams:
            for i in bars.indices where i+1 >= n {
                let slice = bars[(i+1-n)...i]
                let hi = slice.map(\.high).max()!, lo = slice.map(\.low).min()!
                if config.type == .donchian {
                    upper[i] = hi; lower[i] = lo; main[i] = (hi+lo)/2
                } else if hi > lo { main[i] = -100*(hi-close[i])/(hi-lo) }
            }
        case .roc, .momentum:
            for i in bars.indices where i >= n && close[i-n] != 0 {
                main[i] = config.type == .roc ? (close[i]/close[i-n]-1)*100 : close[i]-close[i-n]
            }
        case .cmf, .ad:
            var flow = 0.0, volume = 0.0
            func money(_ c: Candle) -> Double { c.range > 0 ? (2*c.close-c.high-c.low)/c.range*c.volume : 0 }
            for i in bars.indices {
                flow += money(bars[i]); volume += vol[i]
                if config.type == .ad { main[i] = flow; continue }
                if i >= n { flow -= money(bars[i-n]); volume -= vol[i-n] }
                if i+1 >= n && volume > 0 { main[i] = flow/volume }
            }
        case .volumeOsc:
            let short = ema(vol,period:n/2), long = ema(vol,period:n)
            for i in bars.indices {
                if let a = short[i], let b = long[i], b > 0 { main[i] = 100*(a-b)/b }
            }
        case .deviation:
            let bb = bollingerBands(close,period:n,stdDevMultiplier:1)
            for i in bars.indices {
                if let u = bb.upper[i], let mid = bb.middle[i] { main[i] = u-mid }
            }
        case .zigzag:
            var pivot = 0, rising = true
            let threshold = (p["percent"] ?? 3)/100
            main[0] = close[0]
            for i in bars.indices.dropFirst() {
                if rising ? close[i] >= close[pivot] : close[i] <= close[pivot] { pivot = i }
                else if abs(close[i]-close[pivot]) >= threshold*close[pivot] {
                    main[pivot] = close[pivot]; rising.toggle(); pivot = i
                }
            }
            main[pivot] = close[pivot]
        default: break
        }
        let times = bars.map { $0.timestamp.timeIntervalSince1970 }
        var series = ["main":zipSeries(times,main)]
        if upper.contains(where:{ $0 != nil }) {
            series["upper"] = zipSeries(times,upper); series["lower"] = zipSeries(times,lower)
        }
        return IndicatorOutput(config:config,series:series)
    }
}
