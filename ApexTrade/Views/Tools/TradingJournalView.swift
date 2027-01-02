import SwiftUI

struct TradingJournalView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var showAdd = false
    @State private var ticker = ""
    @State private var side: OrderSide = .buy
    @State private var setupTag = "Breakout"
    @State private var entryText = ""
    @State private var exitText = ""
    @State private var qtyText = "1"
    @State private var thesis = ""
    @State private var lessons = ""

    private var validEntry: Bool {
        guard let entry = Double(entryText), entry.isFinite, entry > 0,
              let quantity = Double(qtyText), quantity.isFinite, quantity > 0 else { return false }
        if exitText.isEmpty { return true }
        guard let exit = Double(exitText) else { return false }
        return exit.isFinite && exit > 0
    }

    var body: some View {
        List {
            if env.journalEntries.isEmpty {
                ContentUnavailableView("No Journal Entries", systemImage: "book.closed", description: Text("Log trades, setups, thesis, and lessons learned locally on your device."))
            } else {
                ForEach(env.journalEntries) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("\(entry.side.rawValue.uppercased()) \(entry.symbolTicker) • \(entry.setupTag)")
                                 .font(Desk.heading)
                            Spacer()
                            if let pnl = entry.pnl {
                                Text(PriceFormatter.currency(pnl))
                                     .font(Desk.secondary.monospacedDigit().bold())
                                    .foregroundStyle(pnl >= 0 ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                            }
                        }
                        if !entry.thesis.isEmpty {
                            Text(entry.thesis).font(Desk.caption).foregroundStyle(.secondary)
                        }
                        if !entry.lessonsLearned.isEmpty {
                            Text("Lesson: \(entry.lessonsLearned)").font(Desk.caption).italic()
                        }
                        Text(PriceFormatter.shortDateTime(entry.createdAt))
                             .font(Desk.caption).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
                .onDelete { offsets in
                    env.journalEntries.remove(atOffsets: offsets)
                    env.persistJournal()
                }
            }
        }.deskList()
        .deskTitle("Trading Journal")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    ticker = env.selectedSymbol.ticker
                    entryText = ""; exitText = ""; qtyText = "1"; thesis = ""; lessons = ""
                    showAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            NavigationStack {
                Form {
                    TextField("Symbol", text: $ticker)
                    Picker("Side", selection: $side) {
                        ForEach(OrderSide.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField("Setup Tag (e.g. Pullback, Breakout)", text: $setupTag)
                    TextField("Entry Price", text: $entryText).keyboardType(.decimalPad)
                    TextField("Exit Price (Optional)", text: $exitText).keyboardType(.decimalPad)
                    TextField("Quantity", text: $qtyText).keyboardType(.decimalPad)
                    TextField("Trade Thesis", text: $thesis, axis: .vertical)
                    TextField("Lessons Learned", text: $lessons, axis: .vertical)
                }.deskList()
                .deskTitle("New Entry")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showAdd = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            guard validEntry, let price = Double(entryText), let quantity = Double(qtyText) else { return }
                            let entry = JournalEntry(
                                symbolTicker: ticker.isEmpty ? env.selectedSymbol.ticker : ticker.uppercased(),
                                side: side,
                                setupTag: setupTag,
                                entryPrice: price,
                                exitPrice: Double(exitText),
                                quantity: quantity,
                                thesis: thesis,
                                lessonsLearned: lessons
                            )
                            env.journalEntries.insert(entry, at: 0)
                            env.persistJournal()
                            showAdd = false
                        }.disabled(!validEntry)
                    }
                }
            }
        }
    }
}
