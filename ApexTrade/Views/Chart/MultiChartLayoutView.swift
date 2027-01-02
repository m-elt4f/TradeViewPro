import SwiftUI

struct MultiChartLayoutView: View {
    @Environment(AppEnvironment.self) private var env
    let mode: MultiChartLayoutMode
    @State private var shared = Viewport()
    var body: some View {
        let columns = mode == .splitVertical ? 2 : Int(sqrt(Double(mode.paneCount)))
        VStack(spacing:3) {
            ForEach(0..<(mode.paneCount / columns),id:\.self) { row in
                HStack(spacing:3) {
                    ForEach(0..<columns,id:\.self) { col in
                        let index = row*columns+col
                        GridPane(index:index,symbol:env.paneSymbol(index),shared:$shared)
                    }
                }
            }
        }
    }
}

private struct GridPane: View {
    @Environment(AppEnvironment.self) private var env
    let index: Int
    let symbol: MarketSymbol
    @Binding var shared: Viewport
    @State private var local = Viewport()
    @State private var rows: [Candle] = []
    @State private var source: MarketSymbol?
    @State private var status = "…"
    var body: some View {
        let tf = env.timeframe
        let data = index == 0 ? env.candles : rows
        let resolved = index == 0 ? symbol : (source ?? symbol)
        let epoch = symbol.routes.map { String(env.feedGenerations[$0.provider] ?? 0) }.joined(separator:"-")
        VStack(spacing:1) {
            HStack(spacing:0) {
            Menu {
                ForEach(SymbolCatalog.searchable.filter { $0.supports(tf) }) { sym in
                    Button("\(sym.ticker) · \(sym.exchange)") {
                        if index == 0 { Task { await env.loadChart(symbol:sym,timeframe:tf) } }
                        else { env.paneIDs[index] = sym.id }
                    }
                }
            } label: {
                Text("\(resolved.ticker) \(tf.rawValue) \(index == 0 ? (env.dataFreshness == .realTime && env.livePriceTick == nil ? "REST":env.dataFreshness.badgeText) : status)")
                    .font(Desk.badge).lineLimit(1).minimumScaleFactor(0.6)
            }
            SessionBadge(symbol:resolved,compact:true)
            }
            NativeChart(data:data,outputs:index == 0 ? env.indicatorOutputs : [],type:symbol.sampled || (symbol.daily && tf == .d1) ? .line:.candlestick,
                        precision:symbol.pricePrecision,view:env.isSynchronized ? $shared : $local,paneInterval:tf,paneSymbol:resolved)
                .overlay(alignment:.bottomLeading) { ChartNews(symbol:resolved) }
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(.thinMaterial,in:RoundedRectangle(cornerRadius:8))
        .task(id:symbol.id + tf.rawValue + epoch) {
            guard index != 0 else { return }
            rows = []; source = nil; status = "…"
            do {
                let result = try await MarketDataManager.shared.fetchCandles(symbol:symbol,timeframe:tf)
                try Task.checkCancellation()
                source = result.symbol
                let through = Date()
                rows = Array(result.candles.suffix(1600))
                status = result.freshness == .realTime ? "REST" : result.freshness.badgeText
                guard result.symbol.streams else { return }
                let stream = await TradeHub.shared.subscribe(result.symbol)
                for await event in stream {
                    if Task.isCancelled { return }
                    guard event.time > through && abs(event.time.timeIntervalSinceNow) < 60 else { continue }
                    History.apply(event,to:&rows,timeframe:tf)
                    status = event.time.formatted(date:.omitted,time:.shortened)
                }
            } catch { if !Task.isCancelled { status = "Offline" } }
        }
    }
}
