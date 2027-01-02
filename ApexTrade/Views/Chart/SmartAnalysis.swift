import SwiftUI

actor IntervalDesk {
    static let shared = IntervalDesk()
    private var values = [String:(Date,ChartReading)]()
    private var jobs = [String:Task<ChartReading,Never>]()
    private let market:MarketDataManager
    init(market:MarketDataManager = .shared) { self.market = market }
    func read(_ symbol:MarketSymbol,_ tf:Timeframe) async -> ChartReading {
        let unavailable = ChartReading(text:"No verified "+tf.rawValue+" history on "+symbol.exchange)
        guard symbol.supports(tf),!symbol.sampled else { return unavailable }
        let key = symbol.id+"|"+tf.rawValue
        if let (date,value) = values[key],date.timeIntervalSinceNow > -45,History.bucket(date,tf) == History.bucket(Date(),tf) { return value }
        if let job = jobs[key] { return await job.value }
        let job = Task { [market] in
            guard let result = try? await market.fetchCandles(symbol:symbol,timeframe:tf,fallback:false),
                  result.symbol.id == symbol.id else { return unavailable }
            guard result.freshness != .cached && result.freshness != .unavailable else {
                return ChartReading(text:"Stale cache · comparison paused")
            }
            var value = ChartResearch.reading(symbol:symbol,tf:tf,rows:result.candles,english:true)
            value.stamp = (result.freshness == .realTime ? "REST":result.freshness.badgeText)+" · "+value.stamp
            return value
        }
        jobs[key] = job
        let result = await job.value
        jobs[key] = nil
        if values.count >= 30 { values.removeAll(keepingCapacity:true) }
        values[key] = (Date(),result)
        return result
    }
    nonisolated static func agreement(_ rows:[ChartReading]) -> String {
        let trends = rows.filter { !$0.hasGap }.compactMap(\.trend)
        guard trends.count >= 2 else { return "Need two complete intervals" }
        if Set(trends).count == 1,let trend = trends.first,trend != "Mixed" { return "\(trends.count) agree · "+trend }
        return "Mixed directions · no consensus"
    }
}

struct SmartAnalysis:View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @Binding var levels:[Double]
    @State private var compare = false
    @State private var periods:[Timeframe] = [.m15,.h1,.h4]
    @State private var readings:[Timeframe:ChartReading] = [:]
    @State private var current:ChartReading?
    @State private var updated:Date?
    private var symbol:MarketSymbol { env.selectedSymbol }
    private var tf:Timeframe { env.timeframe }
    private func pin(_ prices:[Double]) {
        env.layoutMode = .single
        env.viewport.value = Viewport()
        levels = prices
        dismiss()
    }
    private func levelsRow(_ row:ChartReading) -> some View {
        ForEach(row.levels.indices,id:\.self) { i in
            Button { pin([row.levels[i]]) } label: {
                HStack {
                    Image(systemName:"scope")
                    Text(i == 0 ? "Support":"Resistance")
                    Spacer()
                    Text(PriceFormatter.format(row.levels[i],precision:symbol.pricePrecision)).monospacedDigit()
                }
            }.accessibilityIdentifier("smart.level."+String(i))
        }
    }
    private func interval(_ i:Int) -> some View {
        let period = periods[i]
        return Section {
            Picker("Interval",selection:$periods[i]) {
                ForEach(Timeframe.allCases.filter { $0 == period || (symbol.supports($0) && !periods.contains($0)) }) { t in
                    Text(t.rawValue).tag(t)
                }
            }
            if let row = readings[period] {
                if let trend = row.trend {
                    Text(trend+"  ·  "+(row.momentum ?? "")).font(.headline)
                    Text(row.stamp).font(.caption).foregroundStyle(.secondary)
                    if row.hasGap { Text("Session breaks or missing bars · excluded from agreement").font(.caption).foregroundStyle(.orange) }
                    levelsRow(row)
                    Button("Open "+period.rawValue+" chart") {
                        let market = symbol
                        dismiss()
                        Task { await env.loadChart(symbol:market,timeframe:period,strictVenue:true) }
                    }
                } else { Text(row.text).foregroundStyle(.secondary) }
            } else { ProgressView() }
        }
    }
    var body:some View {
        NavigationStack {
            List {
                Section {
                    Picker("Analysis",selection:$compare) {
                        Text("Current").tag(false)
                        Text("Compare").tag(true)
                    }.pickerStyle(.segmented)
                    Text(symbol.ticker+" · "+symbol.exchange+" · "+symbol.source).font(.subheadline.bold())
                    if let updated { Text("Snapshot "+updated.formatted(date:.omitted,time:.standard)).font(.caption) }
                    if !levels.isEmpty { Button("Clear highlights") { pin([]) } }
                }
                if compare {
                    Text(IntervalDesk.agreement(periods.compactMap { readings[$0] })).font(.headline)
                    ForEach(periods.indices,id:\.self) { i in interval(i) }
                } else if let current {
                    Section(current.stamp) {
                        if !current.levels.isEmpty {
                            levelsRow(current)
                            Button("Highlight both levels") { pin(current.levels) }
                        }
                        Text(current.text).font(.callout).lineSpacing(3).textSelection(.enabled)
                    }
                    DisclosureGroup("Chart labels") {
                        ForEach(env.findings) { finding in
                            Button(finding.title+" · "+Study.price(finding.price)) { pin([finding.price]) }
                        }
                        let values = env.indicatorOutputs.flatMap { $0.horizontalLevels }
                        ForEach(values.indices,id:\.self) { i in
                            if values.indices.contains(i) {
                                Button(values[i].label+" · "+Study.price(values[i].price)) { pin([values[i].price]) }
                            }
                        }
                        ForEach(env.drawings.filter { $0.symbolID == symbol.id && $0.hidden != true }) { item in
                            Button(item.type == .textAnnotation ? item.text:item.type.rawValue) {
                                env.selectDrawing(item)
                                dismiss()
                            }
                        }
                    }
                } else { ProgressView("Checking closed candles") }
            }.deskList().navigationTitle("Smart analysis").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
                .task(id:symbol.id+tf.rawValue+String(env.isLoadingChart)) {
                    current = nil
                    guard !env.isLoadingChart else { return }
                    let rows = Array(env.candles.suffix(301)),market = symbol,period = tf
                    let fresh = env.dataFreshness
                    let study = await Task.detached {
                        ChartResearch.reading(symbol:market,tf:period,rows:rows,english:true)
                    }.value
                    guard !Task.isCancelled else { return }
                    var result = study
                    result.stamp = fresh == .realTime ? "Exchange candles":fresh.badgeText
                    current = result
                    updated = Date()
                }
                .task(id:symbol.id+periods.map(\.rawValue).joined()+String(compare)) {
                    readings = [:]
                    guard compare else { return }
                    for period in periods {
                        let value = await IntervalDesk.shared.read(symbol,period)
                        guard !Task.isCancelled else { return }
                        readings[period] = value
                    }
                }
        }
    }
}
