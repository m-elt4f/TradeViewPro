import SwiftUI

struct TechnicalScan: View {
    @Environment(AppEnvironment.self) var env
    let onSelect: (MarketSymbol) -> Void
    @State var category = AssetClass.crypto
    @State var filter = "RSI > 50 AND TREND > 0"
    @State var sort = "CHANGE_PCT"
    @State var descending = true
    @State var rows: [String:[String:Double]] = [:]
    @State var sources: [String:String] = [:]
    @State var status = ""
    @State var job: Task<Void,Never>?
    @AppStorage("scans") var saved = ""
    private var matching: [MarketSymbol] {
        SymbolCatalog.defaults.filter { symbol in
            guard symbol.assetClass == category, let data = rows[symbol.id] else { return false }
            return MarketMetrics.matches(filter,data)
        }.sorted {
            let a = rows[$0.id]?[sort] ?? -.infinity, b = rows[$1.id]?[sort] ?? -.infinity
            return descending ? a > b : a < b
        }
    }
    var body: some View {
        List {
            Section("Technical scan • chart interval") {
                Picker("Category",selection:$category) {
                    ForEach(AssetClass.allCases) { Text($0.rawValue).tag($0) }
                }.disabled(job != nil)
                TextField("Filter",text:$filter,axis:.vertical).textInputAutocapitalization(.characters).autocorrectionDisabled()
                DisclosureGroup("Criteria and saved filters") {
                    Text("Use > < >= <= with AND or OR. " + MarketMetrics.names.joined(separator:", ")).font(Desk.caption)
                    Text("Change vs previous candle. MACD histogram, trend above EMA20 (+1) or below (−1), breakout vs prior 20 bars (+1/−1), RSI and ATR over 14 bars.").font(Desk.caption)
                    Button("Save filter") {
                        let expr = MarketMetrics.normalize(filter).replacingOccurrences(of:"\n",with:" ")
                        if !saved.components(separatedBy:"\n").contains(expr) { saved += expr+"\n" }
                    }
                    ForEach(saved.components(separatedBy:"\n").filter { !$0.isEmpty },id:\.self) { expr in
                        Button(expr) { filter = expr }
                    }
                }
                Picker("Sort",selection:$sort) { ForEach(MarketMetrics.names,id:\.self) { Text($0) } }
                Toggle("Descending",isOn:$descending)
                if job == nil {
                    if MarketMetrics.matches(filter,[:],syntaxOnly:true) {
                        Button("Scan \(env.timeframe.rawValue)") { scan() }
                    } else { Text("Check your filter").foregroundStyle(.orange) }
                } else { Button("Stop scan") { job?.cancel() } }
                if !status.isEmpty { Text(status).font(Desk.caption).foregroundStyle(.secondary) }
            }
            ForEach(matching) { sym in
                Button { onSelect(sym) } label: {
                    MarketIcon(symbol:sym,size:22)
                    LabeledContent(sym.ticker + " · " + (sources[sym.id] ?? ""),value:rows[sym.id]?[sort].map { PriceFormatter.format($0,precision:3) } ?? "—")
                }
            }
        }.deskList().onDisappear { job?.cancel() }
    }
    private func scan() {
        let symbols = SymbolCatalog.defaults.filter { $0.assetClass == category }
        let tf = env.timeframe
        rows = [:]; sources = [:]
        job = Task {
            defer { job = nil }
            var missing = 0
            for (i,sym) in symbols.enumerated() {
                if Task.isCancelled { return }
                status = "\(i+1)/\(symbols.count) · \(sym.ticker)"
                do {
                    let data = try await MarketDataManager.shared.fetchCandles(symbol:sym,timeframe:tf)
                    rows[sym.id] = MarketMetrics.values(Array(data.candles.suffix(300)))
                    sources[sym.id] = data.symbol.exchange + " " + (data.freshness == .realTime ? "REST" : data.freshness.badgeText)
                } catch { missing += 1 }
            }
            status = "\(tf.rawValue) • \(rows.count) loaded • \(missing) unavailable"
        }
    }
}
