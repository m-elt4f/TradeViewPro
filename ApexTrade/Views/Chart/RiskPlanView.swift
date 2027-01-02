import SwiftUI

struct RiskPlanView:View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    let item:DrawingObject
    @State private var futures = true
    @State private var leverage = 1.0
    @AppStorage("risk.demo.percent") private var percent = "1"
    var body:some View {
        let account = env.paperEngine.account
        let book = env.paperEngine.spot
        let cash = futures ? account.cashBalance:book.cash-book.reserved(nil)
        let fee = futures ? account.feeBps ?? 0:10
        NavigationStack {
            Form {
                if let p = PositionPlan(item) {
                    Section(env.selectedSymbol.ticker+" · "+item.type.rawValue) {
                        LabeledContent("Entry",value:Study.price(p.entry))
                        LabeledContent("SL · distance",value:Study.price(p.stop)+" · −"+Study.price(p.risk))
                        LabeledContent("TP · distance",value:Study.price(p.target)+" · +"+Study.price(p.reward))
                        LabeledContent("Risk / reward",value:String(format:"1 : %.2f",p.ratio))
                    }
                    Section("Budget") {
                        Picker("Account",selection:$futures) {
                            Text("Spot").tag(false); Text("Futures").tag(true)
                        }.pickerStyle(.segmented)
                        LabeledContent("Free cash",value:PriceFormatter.currency(cash))
                        LabeledContent("Risk %") {
                            TextField("1",text:$percent).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        }
                        if futures { Stepper("Leverage \(Int(leverage))×",value:$leverage,in:1...20) }
                    }.listRowBackground(Desk.menuCard)
                    Section("Example · capped by cash and margin") {
                        if !env.paperReady || !["USD","USDT"].contains(env.selectedSymbol.quoteCurrency) || env.selectedSymbol.daily {
                            Text("Needs a loaded demo balance and a USD or USDT price per unit.")
                        } else if !futures && !p.long {
                            Text("Spot cannot open a short. Choose Futures.")
                        } else if let result = p.size(cash:cash,percent:Double(percent.replacingOccurrences(of:",",with:".")) ?? 0,leverage:futures ? leverage:1,bps:fee) {
                            LabeledContent("Units",value:Study.price(result.size))
                            LabeledContent("Capital",value:PriceFormatter.currency(result.margin))
                            LabeledContent("At stop",value:PriceFormatter.currency(-result.loss))
                            LabeledContent("At target",value:PriceFormatter.currency(result.gain))
                            LabeledContent("Fees at stop",value:PriceFormatter.currency(result.fees))
                            Text("Drawing prices, independent of live quotes. Includes both fill fees. Excludes gaps, slippage and funding. Assumes one unit per contract.").font(Desk.detail)
                        } else { Text("Check balance and risk (0–100%). Reduce leverage if liquidation precedes the stop.") }
                    }.listRowBackground(Desk.menuCard)
                } else { Text("Use positive prices. Place the stop below entry for long or above for short. Put the target on the opposite side.") }
            }.deskList().deskTitle("Demo risk")
                .toolbar { Button("Done") { dismiss() } }
        }
    }
}
