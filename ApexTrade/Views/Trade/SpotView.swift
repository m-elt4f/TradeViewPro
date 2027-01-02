import SwiftUI

struct SpotView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var ticket = false
    @State private var page = 0
    private var book: SpotBook { env.paperEngine.spot }
    private var value: Double? {
        var sum = book.cash
        for lot in book.lots.values {
            guard let price = env.freshPrice(lot.id) else { return nil }
            sum += lot.units*price
        }
        return sum
    }
    var body: some View {
        VStack(spacing:10) {
            VStack(alignment:.leading,spacing:8) {
                HStack {
                    VStack(alignment:.leading) {
                        Text("SPOT · VIRTUAL PORTFOLIO").font(.caption2.bold())
                        Text(value.map { PriceFormatter.currency($0) } ?? "Awaiting trades").font(.title2.bold())
                    }
                    Spacer()
                    Button("New Order") { ticket = true }.buttonStyle(.borderedProminent)
                }
                Text("Cash \(PriceFormatter.currency(book.cash)) · Fees \(PriceFormatter.currency(book.fees))")
                Text("Realized \(PriceFormatter.currency(book.realized)) · Open \(openPnL)")
            }.font(.caption.monospacedDigit()).padding().liquidGlassCard(cornerRadius:18).padding(.horizontal)
            Picker("Activity",selection:$page) {
                Text("Holdings").tag(0); Text("Orders").tag(1); Text("History").tag(2)
            }.pickerStyle(.segmented).padding(.horizontal)
            List {
                if page == 0 {
                    if book.lots.isEmpty { Text("Choose a USD or USDT pair on Charts to begin your demo.").foregroundStyle(.secondary) }
                    ForEach(book.lots.values.sorted { $0.id < $1.id }) { lot in
                        VStack(alignment:.leading,spacing:5) {
                            Text(lot.ticker+" · "+lot.units.formatted(.number.precision(.fractionLength(0...9)))).bold()
                            Text("Average incl. fees "+PriceFormatter.format(lot.average))
                            if let price = env.freshPrice(lot.id) {
                                Text("Open P&L "+PriceFormatter.currency(price*lot.units-lot.cost))
                            } else { Text("Awaiting recent trade") }
                        }.font(.subheadline.monospacedDigit())
                    }
                } else {
                    ForEach(page == 1 ? book.orders:book.history) { order in
                        HStack {
                            VStack(alignment:.leading) {
                                Text(order.side.rawValue+" "+order.ticker+" · "+order.status.rawValue).bold()
                                Text("\(String(order.quantity)) @ \(PriceFormatter.format(order.filledPrice ?? order.limitPrice ?? 0))")
                                Text((order.filledAt ?? order.createdAt).formatted()).font(.caption)
                            }
                            if page == 1 {
                                Spacer()
                                Button("Cancel",role:.destructive) {
                                    env.paperEngine.spot.cancel(order.id)
                                    Task { await env.persistPaperState() }
                                }
                            }
                        }
                    }
                }
            }.scrollContentBackground(.hidden)
        }.sheet(isPresented:$ticket) { SpotTicket() }
    }

    private var openPnL: String {
        guard let value else { return "—" }
        return PriceFormatter.currency(value-book.cash-book.lots.values.reduce(0) { $0+$1.cost })
    }
}

private struct SpotTicket: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var side = OrderSide.buy
    @State private var kind = OrderType.market
    @State private var amount = ""
    @State private var limit = ""
    @State private var issue = ""
    var body: some View {
        let s = env.selectedSymbol
        NavigationStack {
            Form {
                Section(s.exchange+" · "+s.ticker) {
                    LabeledContent("Recent trade",value:env.freshPrice(s.id).map { PriceFormatter.format($0,precision:s.pricePrecision) } ?? "Unavailable")
                    Picker("Side",selection:$side) { ForEach(OrderSide.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                    Picker("Order",selection:$kind) { ForEach(OrderType.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                    TextField("Asset quantity",text:$amount).keyboardType(.decimalPad)
                    if kind == .limit { TextField("Limit price",text:$limit).keyboardType(.decimalPad) }
                    let book = env.paperEngine.spot
                    Text("Free cash "+PriceFormatter.currency(book.cash-book.reserved(nil)))
                    Text("Available units "+String((book.lots[s.id]?.units ?? 0)-book.reserved(s.id)))
                }
                Text("10 bp per fill · 2 bp market slippage. Full quantities only. Resting limits reserve cash or units. USD and USDT are equal demo units. No borrowing.")
                    .font(.footnote)
                if !issue.isEmpty { Text(issue).foregroundStyle(.orange) }
                Button("Submit demo "+side.rawValue) {
                    do {
                        let quote = env.quotes[s.id]
                        try env.paperEngine.spot.submit(s,side:side,units:Double(amount) ?? 0,limit:kind == .limit ? (Double(limit) ?? 0):nil,quote:quote)
                        Task { await env.persistPaperState() }
                        dismiss()
                    } catch { issue = error.localizedDescription }
                }.disabled(env.freshPrice(s.id) == nil)
            }.navigationTitle("DEMO · Spot").navigationBarTitleDisplayMode(.inline)
             .toolbar { Button("Cancel") { dismiss() } }
        }
    }
}
