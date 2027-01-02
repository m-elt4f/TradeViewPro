import SwiftUI

struct StrategyLab: View {
    @Environment(AppEnvironment.self) private var env
    @AppStorage("strategy") var rule = "C EMA12 C EMA26 >"
    @AppStorage("strategy.library") var library = ""
    @AppStorage("strategy.fees") var fees = 10.0
    @AppStorage("strategy.slip") var slip = 5.0
    @AppStorage("strategy.size") var size = 50.0
    @State private var result: Backtest?
    @State private var error = ""
    @State private var busy = false
    @State private var sample = ""
    @State private var capital = 10000.0

    var body: some View {
        Form {
            Section("Long or cash • \(env.selectedSymbol.ticker) \(env.timeframe.rawValue)") {
                TextField("Signal",text:$rule,axis:.vertical).autocorrectionDisabled().textInputAutocapitalization(.characters)
                Text("Positive means long. Zero or negative exits. Enter operands before operators, e.g. C RSI14 50 >. Combine comparisons with AND or OR. Use O H L C V, SMA, EMA, RSI, WMA or LAG with a period.").font(Desk.caption)
                Button("Save strategy") {
                    let line = rule.split(whereSeparator:\.isWhitespace).joined(separator:" ")
                    if !line.isEmpty && !library.components(separatedBy:"\n").contains(line) { library += line+"\n" }
                }
                ForEach(library.components(separatedBy:"\n").filter { !$0.isEmpty },id:\.self) { entry in
                    Button(entry) { rule = entry }
                }
            }
            Section("Assumptions") {
                LabeledContent("Starting balance") { TextField("Balance",value:$capital,format:.number).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                Stepper("Allocation \(Int(size))%",value:$size,in:1...100)
                Stepper("Fees \(Int(fees)) bp per side",value:$fees,in:0...500)
                Stepper("Slippage \(Int(slip)) bp per side",value:$slip,in:0...500)
                Text("Signals use completed closes, executed at the following open. Last loaded bar excluded as potentially incomplete. Exit at final close. Full fills, no market impact beyond slippage.").font(Desk.caption)
                Button(busy ? "Testing…" : "Run backtest") { run() }.disabled(busy)
                if !error.isEmpty { Text(error).foregroundStyle(.orange) }
            }
            if let result {
                Section(sample) {
                    Canvas { context,size in
                        let minV = result.equity.min() ?? 0
                        let range = max(0.01,(result.equity.max() ?? 1)-minV)
                        var path = Path()
                        for (i,v) in result.equity.enumerated() {
                            let pt = CGPoint(x:size.width*Double(i)/Double(result.equity.count-1),y:size.height*(1-(v-minV)/range))
                            if i == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
                        }
                        context.stroke(path,with:.color(.cyan),lineWidth:2)
                    }.frame(height:130)
                    LabeledContent("Net P&L",value:PriceFormatter.format((result.equity.last ?? 0)-(result.equity.first ?? 0)))
                    LabeledContent("Trades",value:String(result.profits.count))
                    LabeledContent("Win rate",value:String(format:"%.2f%%",result.winRate))
                    LabeledContent("Max drawdown",value:String(format:"%.2f%%",result.drawdown))
                    LabeledContent("Profit factor",value:result.profitFactor.map { String(format:"%.2f",$0) } ?? "No losses")
                }
            }
        }.deskList().deskTitle("Strategy lab")
    }

    func run() {
        busy = true; error = ""; result = nil
        let rows = Array(env.candles.dropLast()), formula = rule, balance = capital, fee = fees, impact = slip, allocation = size
        sample = "\(env.selectedSymbol.ticker) · \(rows.count) × \(env.timeframe.rawValue) · \(formula)"
        Task {
            defer { busy = false }
            do {
                result = try await Task.detached {
                    try Backtest.run(rows,signal:formula,balance:balance,fees:fee,slip:impact,allocation:allocation)
                }.value
            } catch { self.error = error.localizedDescription }
        }
    }
}
