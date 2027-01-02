import SwiftUI

struct PaperTradingView: View {
    @Environment(AppEnvironment.self) private var env
    @AppStorage("demo.futures") private var futures = false
    @State private var showOrderSheet = false
    @State private var selectedSegment = 0
    @State private var alertMessage: String?

    private var equity: Double {
        env.paperEngine.totalEquity(livePrices: env.positionMarks())
    }

    private var unrealized: Double {
        env.paperEngine.totalUnrealizedPnL(livePrices: env.positionMarks())
    }

    private var marked: Bool {
        env.paperEngine.positions.allSatisfy { env.freshPrice($0.symbolID) != nil }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Picker("DEMO",selection:$futures) {
                    Text("Spot").tag(false)
                    Text("Futures").tag(true)
                }.pickerStyle(.segmented).padding(.horizontal)
                if !env.paperReady { ProgressView() }
                else if !futures { SpotView() }
                else {
                VStack(spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("SIMULATED EQUITY (PAPER ONLY)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.secondary)
                            Text(marked ? PriceFormatter.currency(equity) : "Awaiting quotes")
                                .font(.title.bold().monospacedDigit())
                        }
                        Spacer()
                        Button { showOrderSheet = true } label: {
                            Label("New Order", systemImage: "plus")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .liquidGlassPill(isActive: true)
                        }
                        .buttonStyle(.plain)
                    }

                    HStack {
                        statItem("Cash", PriceFormatter.currency(env.paperEngine.account.cashBalance))
                        Spacer()
                        let unrealized = self.unrealized
                        statItem("Unrealized", marked ? PriceFormatter.currency(unrealized) : "—", color: unrealized >= 0 ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                        Spacer()
                        statItem("Realized", PriceFormatter.currency(env.paperEngine.account.realizedPnL), color: env.paperEngine.account.realizedPnL >= 0 ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                        Spacer()
                        statItem("Win Rate", String(format: "%.0f%%", env.paperEngine.winRatePercent))
                    }
                }
                .padding(14)
                .liquidGlassCard(cornerRadius: 20)
                .padding(.horizontal, 12)

                Picker("View", selection: $selectedSegment) {
                    Text("Positions (\(env.paperEngine.positions.count))").tag(0)
                    Text("Orders (\(env.paperEngine.openOrders.count))").tag(1)
                    Text("History (\(env.paperEngine.closedTrades.count))").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12)

                List {
                    if selectedSegment == 0 {
                        if env.paperEngine.positions.isEmpty {
                            ContentUnavailableView("No Open Positions", systemImage: "chart.bar.xaxis", description: Text("Place a simulated order to track PnL, SL/TP, and risk/reward."))
                        } else {
                            ForEach(env.paperEngine.positions) { pos in
                                let current = env.freshPrice(pos.symbolID) ?? pos.entryPrice
                                let pnl = pos.unrealizedPnL(currentPrice: current)
                                let pct = pos.unrealizedPnLPercent(currentPrice: current)
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text("\(pos.side == .buy ? "LONG":"SHORT") \(pos.ticker)".uppercased()).font(.headline)
                                        Spacer()
                                        Text(env.freshPrice(pos.symbolID) == nil ? "Awaiting live price" : "\(PriceFormatter.currency(pnl)) (\(PriceFormatter.signedPercent(pct)))")
                                            .font(.subheadline.monospacedDigit().bold())
                                            .foregroundStyle(pnl >= 0 ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                                    }
                                    Text("Mark "+(env.freshPrice(pos.symbolID).map { PriceFormatter.format($0) } ?? "—")+" · "+String(Int(pos.leverage ?? 1))+"× · Margin "+PriceFormatter.currency(pos.margin))
                                        .font(.caption.monospacedDigit())
                                    Text("Est. liquidation "+PriceFormatter.format(pos.liquidation())+" · Funding "+PriceFormatter.currency(pos.funding()))
                                        .font(.caption.monospacedDigit())
                                    Text("SL "+(pos.stopLoss.map { PriceFormatter.format($0) } ?? "—")+" · TP "+(pos.takeProfit.map { PriceFormatter.format($0) } ?? "—"))
                                        .font(.caption)
                                    if SymbolCatalog.symbol(forID:pos.symbolID)?.id != pos.symbolID {
                                        Text("Original venue unavailable. Simulation paused.").font(.caption).foregroundStyle(.orange)
                                    }
                                    HStack {
                                        Text("Qty \(PriceFormatter.format(pos.quantity, precision: 4)) @ \(PriceFormatter.format(pos.entryPrice))")
                                            .font(.caption).foregroundStyle(.secondary)
                                        Spacer()
                                        if let rr = pos.riskRewardRatio {
                                            Text("R:R \(String(format: "%.2f", rr))").font(.caption2.bold())
                                        }
                                        Button("Close") {
                                            if let current = env.freshPrice(pos.symbolID), let _ = try? env.paperEngine.closePosition(id: pos.id, at: current) {
                                                Task { await env.persistPaperState() }
                                            }
                                        }
                                        .font(.caption.bold())
                                        .buttonStyle(.bordered)
                                        .disabled(env.freshPrice(pos.symbolID) == nil)
                                    }
                                }
                            }
                        }
                    } else if selectedSegment == 1 {
                        ForEach(env.paperEngine.openOrders) { ord in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("\(ord.side.rawValue) \(ord.type.rawValue) • \(ord.ticker)").font(.subheadline.bold())
                                    if SymbolCatalog.symbol(forID:ord.symbolID)?.id != ord.symbolID {
                                        Text("Original venue unavailable. Order paused.").font(.caption).foregroundStyle(.orange)
                                    }
                                    Text("Qty \(PriceFormatter.format(ord.quantity, precision: 4)) @ \(ord.limitPrice.map { PriceFormatter.format($0) } ?? "MKT")")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Cancel", role: .destructive) {
                                    env.paperEngine.cancelOrder(id: ord.id)
                                    Task { await env.persistPaperState() }
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    } else {
                        ForEach(env.paperEngine.closedTrades) { trade in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("\(trade.side.rawValue) \(trade.ticker) • \(trade.exitReason)").font(.subheadline.bold())
                                    Text("Fees "+PriceFormatter.currency(trade.fees ?? 0)+" · Funding "+PriceFormatter.currency(trade.fundingCost ?? 0)).font(.caption2)
                                    Text("Entry \(PriceFormatter.format(trade.entryPrice)) → Exit \(PriceFormatter.format(trade.exitPrice))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(PriceFormatter.currency(trade.realizedPnL))
                                    .font(.subheadline.monospacedDigit().bold())
                                    .foregroundStyle(trade.realizedPnL >= 0 ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("DEMO · Paper Trading").navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showOrderSheet) {
                OrderEntrySheet()
            }
            .alert("Paper Trade", isPresented: Binding(get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } })) {
                Button("OK") {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    private func statItem(_ label: String, _ value: String, color: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10)).foregroundStyle(.secondary)
            Text(value).font(.caption.monospacedDigit().bold()).foregroundStyle(color)
        }
    }
}

struct OrderEntrySheet: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var side: OrderSide = .buy
    @State private var type: OrderType = .market
    @State private var leverage = 1.0
    @State private var funding = 1.0
    @State private var quantityText = "0.1"
    @State private var limitPriceText = ""
    @State private var stopLossText = ""
    @State private var takeProfitText = ""
    @State private var errorMessage: String?

    private var currentPrice: Double {
        env.freshPrice(env.selectedSymbol.id) ?? 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Paper account • costs per fill") {
                    Stepper("Fee \(Int(env.paperEngine.account.feeBps ?? 0)) bp",value:Binding(
                        get:{env.paperEngine.account.feeBps ?? 0},set:{env.paperEngine.account.feeBps = $0; Task { await env.persistPaperState() }}),in:0...500)
                    Stepper("Market slippage \(Int(env.paperEngine.account.slippageBps ?? 0)) bp",value:Binding(
                        get:{env.paperEngine.account.slippageBps ?? 0},set:{env.paperEngine.account.slippageBps = $0; Task { await env.persistPaperState() }}),in:0...500)
                    Stepper("Leverage \(Int(leverage))×",value:$leverage,in:1...20)
                    Stepper("Funding \(Int(funding)) bp / 8h",value:$funding,in:-10...10)
                    Text("Isolated futures simulation using the selected spot trade as mark. 0.5% maintenance. Fixed demo funding per full 8h held on entry value. Positive rates debit longs and credit shorts. Limits fill at the limit on observed trades. USD and USDT use equal virtual units.").font(.caption)
                }
                Section("Simulated Order • \(env.selectedSymbol.ticker)") {
                    Picker("Side", selection: $side) {
                        Text("Long").tag(OrderSide.buy); Text("Short").tag(OrderSide.sell)
                    }
                    .pickerStyle(.segmented)

                    Picker("Type", selection: $type) {
                        ForEach(OrderType.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Text("Current Price")
                        Spacer()
                        Text(currentPrice > 0 ? PriceFormatter.format(currentPrice, precision: env.selectedSymbol.pricePrecision) : "Unavailable")
                            .monospacedDigit().bold()
                    }
                    TextField("Quantity", text: $quantityText).keyboardType(.decimalPad)
                    if type == .limit {
                        TextField("Limit Price", text: $limitPriceText).keyboardType(.decimalPad)
                    }
                    if let qty = Double(quantityText),qty > 0 {
                        let px = type == .market ? currentPrice : Double(limitPriceText) ?? 0
                        if px > 0 { LabeledContent("Initial margin ≈",value:PriceFormatter.currency(qty*px/leverage)) }
                    }
                    TextField("Stop Loss (Optional)", text: $stopLossText).keyboardType(.decimalPad)
                    TextField("Take Profit (Optional)", text: $takeProfitText).keyboardType(.decimalPad)
                }

                if let entry = type == .market ? (currentPrice > 0 ? currentPrice : nil) : Double(limitPriceText),
                   let sl = Double(stopLossText), let tp = Double(takeProfitText) {
                    Section("Risk / Reward Preview") {
                        let rr = PaperTradingEngine.calculateRiskReward(entry: entry, stopLoss: sl, takeProfit: tp)
                        Text("Estimated R:R Ratio: 1 : \(String(format: "%.2f", rr))").bold()
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(LiquidGlassTheme.bearish).font(.caption)
                    }
                }

                Section {
                    Button(side == .buy ? "Submit demo long" : "Submit demo short") {
                        submit()
                    }
                    .frame(maxWidth: .infinity)
                    .bold()
                    .disabled(currentPrice <= 0)
                }
            }
            .navigationTitle("Order Ticket")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func submit() {
        guard currentPrice > 0,stopLossText.isEmpty || Double(stopLossText) != nil,
              takeProfitText.isEmpty || Double(takeProfitText) != nil,
              let qty = Double(quantityText), qty > 0 else {
            errorMessage = "Enter a valid quantity."
            return
        }
        do {
            _ = try env.paperEngine.placeOrder(
                symbol: env.selectedSymbol,
                side: side,
                type: type,
                quantity: qty,
                currentMarketPrice: currentPrice,
                limitPrice: Double(limitPriceText),
                stopLoss: Double(stopLossText),
                takeProfit: Double(takeProfitText),leverage:leverage,fundingBps:funding
            )
            Task { await env.persistPaperState() }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
