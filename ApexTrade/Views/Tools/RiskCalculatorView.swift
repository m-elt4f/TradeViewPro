import SwiftUI

struct RiskCalculatorView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var accountEquityText = "100000"
    @State private var riskPercentText = "1.0"
    @State private var entryText = ""
    @State private var stopLossText = ""
    @State private var takeProfitText = ""

    private var equity: Double { Double(accountEquityText) ?? 0 }
    private var riskPct: Double { Double(riskPercentText) ?? 0 }
    private var entry: Double { Double(entryText) ?? 0 }
    private var stopLoss: Double { Double(stopLossText) ?? 0 }
    private var takeProfit: Double { Double(takeProfitText) ?? 0 }

    private var sizing: (units: Double, dollarRisk: Double, notional: Double) {
        PaperTradingEngine.calculatePositionSize(
            accountEquity: equity,
            riskPercent: riskPct,
            entryPrice: entry,
            stopLossPrice: stopLoss
        )
    }

    private var riskReward: Double {
        PaperTradingEngine.calculateRiskReward(entry: entry, stopLoss: stopLoss, takeProfit: takeProfit)
    }

    var body: some View {
        Form {
            Section("Inputs") {
                HStack {
                    Text("Account Equity")
                    TextField("100000", text: $accountEquityText).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                }
                HStack {
                    Text("Risk % per Trade")
                    TextField("1.0", text: $riskPercentText).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                }
                HStack {
                    Text("Entry Price")
                    TextField("100", text: $entryText).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                }
                HStack {
                    Text("Stop Loss")
                    TextField("95", text: $stopLossText).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                }
                HStack {
                    Text("Take Profit")
                    TextField("112", text: $takeProfitText).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                }
                let canMark = env.paperEngine.positions.allSatisfy { env.freshPrice($0.symbolID) != nil }
                Button("Use Active Paper Equity & Price") {
                    accountEquityText = String(format: "%.2f", env.paperEngine.totalEquity(livePrices: env.livePriceDictionary))
                    if let p = env.freshPrice(env.selectedSymbol.id) {
                        entryText = String(format:"%.*f",env.selectedSymbol.pricePrecision,p)
                    }
                }
                .disabled(!canMark || env.freshPrice(env.selectedSymbol.id) == nil)
            }

            Section("Calculated Output") {
                LabeledContent("Max Dollar Risk", value: PriceFormatter.currency(sizing.dollarRisk))
                LabeledContent("Recommended Units", value: PriceFormatter.format(sizing.units, precision: 4))
                LabeledContent("Notional Value", value: PriceFormatter.currency(sizing.notional))
                LabeledContent("Risk / Reward Ratio", value: "1 : \(String(format: "%.2f", riskReward))")
            }
        }.deskList()
        .navigationTitle("Risk Calculator")
    }
}
