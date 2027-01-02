import SwiftUI

struct SpreadView: View {
    @Environment(AppEnvironment.self) private var model
    @Environment(\.dismiss) private var dismiss
    let primary: MarketSymbol
    let bars: [Candle]
    let timeframe: Timeframe
    @State private var comparison: MarketSymbol?
    @State private var multiplier = 1.0
    @State private var viewport = Viewport()
    @State private var results: [Candle] = []
    @State private var status = "Choose a comparison market"
    var body: some View {
        NavigationStack {
            VStack {
                Menu(comparison?.ticker ?? "Select second market") {
                    ForEach(SymbolCatalog.searchable.filter { $0.id != primary.id && $0.quoteCurrency == primary.quoteCurrency }) { sym in
                        Button(sym.ticker + " · " + sym.exchange) { comparison = sym; load(sym) }
                    }
                }
                LabeledContent("Second market weight") {
                    TextField("Weight",value:$multiplier,format:.number)
                        .multilineTextAlignment(.trailing).keyboardType(.decimalPad)
                }
                if let comparison {
                    Button("Recalculate \(primary.ticker) − \(comparison.ticker) × \(multiplier.formatted())") { load(comparison) }
                }
                Text(status).font(Desk.caption)
                if !results.isEmpty {
                    NativeChart(data:results,outputs:[],type:.line,precision:primary.pricePrecision,view:$viewport)
                }
                Spacer()
                Text("Snapshot of matching closes only, in \(primary.quoteCurrency). No synthetic highs, lows or trade volume.").font(Desk.caption)
            }
            .padding()
            .deskTitle("Spread")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
    private func load(_ symbol: MarketSymbol) {
        results = []; status = "Loading…"
        let weight = multiplier
        Task {
            do {
                let secondary = try await MarketDataManager.shared.fetchCandles(symbol:symbol,timeframe:timeframe,fallback:false)
                guard comparison?.id == symbol.id else { return }
                let lookup = Dictionary(secondary.candles.map { ($0.timestamp,$0.close) },uniquingKeysWith:{ _,last in last })
                let series: [Candle] = bars.compactMap { bar in
                    guard let second = lookup[bar.timestamp] else { return nil }
                    let value = bar.close-weight*second
                    guard value.isFinite else { return nil }
                    return Candle(timestamp:bar.timestamp,open:value,high:value,low:value,close:value,volume:0)
                }
                results = series
                viewport = Viewport()
                status = "\(series.count) aligned \(timeframe.rawValue) closes • \(symbol.exchange) \(secondary.freshness == .realTime ? "REST" : secondary.freshness.badgeText)"
            } catch { status = error.localizedDescription }
        }
    }
}
