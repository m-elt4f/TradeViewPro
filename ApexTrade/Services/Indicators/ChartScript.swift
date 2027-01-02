import Foundation

enum ChartScript {
    static let example = """
    input fast 9
    input slow 21
    let a C SMA:fast
    let b C SMA:slow
    plot a
    plot b
    buy a b crossover
    sell a b crossunder
    """
    struct Result: Sendable {
        var config: IndicatorConfig
        var output: IndicatorOutput
    }
    static func run(_ config: IndicatorConfig,on data: [Candle]) throws -> Result {
        guard let source = config.script,source.utf8.count <= 3072 else { throw Formula.Issue.invalid("Line 1 · maximum 3072 bytes") }
        let bars = Array(data.suffix(3000))
        let times = bars.map { $0.timestamp.timeIntervalSince1970 }
        var inputs = [String:Double]()
        var locals = [String:Formula.Series]()
        var plots = [String:[IndicatorSeriesPoint]]()
        var work = 0
        var lines = 0
        for (offset,line) in source.components(separatedBy:"\n").enumerated() {
            try Task.checkCancellation()
            let parts = line.uppercased().split(whereSeparator:\.isWhitespace).map(String.init)
            guard let op = parts.first,!op.hasPrefix("#") else { continue }
            func error(_ text:String) -> Formula.Issue { .invalid("Line \(offset+1) · "+text) }
            lines += 1
            work += parts.count
            guard work <= 140,lines <= 18 else { throw error("Maximum 18 statements and 140 tokens") }
            var tokens = Array(parts.dropFirst())
            var name = ""
            if op == "INPUT" || op == "LET" {
                guard tokens.count >= 2 else { throw error("Expected a name and value") }
                name = tokens.removeFirst()
                guard name.range(of:"^[A-Z][A-Z0-9_]{0,19}$",options:.regularExpression) != nil,
                      locals[name] == nil,inputs[name] == nil,
                      (try? Formula.evaluate(name,on:[])) == nil,
                      !["AND","OR","NOT","CROSS","CROSSOVER","CROSSUNDER"].contains(name),
                      !["SMA","EMA","RSI","LAG","WMA"].contains(String(name.prefix(3))) else { throw error("Invalid or reserved name") }
            }
            if op == "INPUT" {
                guard tokens.count == 1,let n = Int(tokens[0]),(1...500).contains(n) else { throw error("Input default must be 1…500") }
                let value = config.parameters[name] ?? Double(n)
                guard (1...500).contains(value),value.rounded() == value else { throw error("Input outside 1…500") }
                inputs[name] = value
                continue
            }
            let expanded = try tokens.map { token -> String in
                if let n = inputs[token] { return String(Int(n)) }
                if token.contains(":") {
                    let pair = token.components(separatedBy:":")
                    guard pair.count == 2,let n = inputs[pair[1]],["SMA","EMA","RSI","LAG"].contains(pair[0]) else { throw error("Unknown function or input") }
                    return pair[0]+String(Int(n))
                }
                guard !token.hasPrefix("WMA") else { throw error("Use SMA or EMA") }
                return token
            }
            let values: Formula.Series
            do { values = try Formula.evaluate(expanded.joined(separator:" "),on:bars,variables:locals) }
            catch let issue { throw Formula.Issue.invalid("Line \(offset+1) · "+issue.localizedDescription) }
            switch op {
            case "LET": locals[name] = values
            case "PLOT":
                let key = plots["line1"] == nil ? "line1":"line2"
                guard plots[key] == nil else { throw error("Maximum two plots") }
                plots[key] = TechnicalIndicators.zipSeries(times,values.map { value in
                    guard let value,abs(value) <= 1e15 else { return nil }
                    return value
                })
            case "BUY","SELL":
                guard plots[op] == nil else { throw error("Duplicate marker") }
                plots[op] = bars.indices.compactMap { i in
                    guard let v = values[i],v.isFinite,v > 0 else { return nil }
                    return IndicatorSeriesPoint(time:times[i],value:op == "BUY" ? bars[i].low:bars[i].high)
                }
            default: throw error("Use input, let, plot, buy or sell")
            }
        }
        guard !plots.isEmpty else { throw Formula.Issue.invalid("Line 1 · add plot, buy or sell") }
        var saved = config
        saved.parameters = inputs
        if plots["line1"] == nil { saved.overlay = true }
        return Result(config:saved,output:IndicatorOutput(config:saved,series:plots))
    }
}
