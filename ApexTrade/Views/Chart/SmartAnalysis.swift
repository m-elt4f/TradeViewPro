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
                    Text(trend+"  ·  "+(row.momentum ?? "")).font(Desk.heading)
                    Text(row.stamp).font(Desk.caption).foregroundStyle(.secondary)
                    if row.hasGap { Text("Session breaks or missing bars · excluded from agreement").font(Desk.caption).foregroundStyle(.orange) }
                    levelsRow(row)
                    Button("Open "+period.rawValue+" chart") {
                        let market = symbol
                        dismiss()
                        Task { await env.loadChart(symbol:market,timeframe:period,strictVenue:true) }
                    }
                } else { Text(row.text).foregroundStyle(.secondary) }
            } else { ProgressView() }
        }.listRowBackground(Desk.menuCard)
    }
    private var context:String {
        let venue = symbol.exchange.caseInsensitiveCompare(symbol.source) == .orderedSame ? symbol.source : symbol.exchange+" · "+symbol.source
        return symbol.ticker+" · "+venue
    }
    private var header:some View {
        Section {
            Picker("Analysis",selection:$compare) {
                Text("Current").tag(false)
                Text("Compare").tag(true)
            }.pickerStyle(.segmented)
            Text(context).font(Desk.action)
            if let updated { Text("Snapshot \(updated.formatted(date:.omitted,time:.standard))").font(Desk.caption) }
            if !levels.isEmpty { Button("Clear highlights") { pin([]) } }
        }.listRowBackground(Desk.menuCard)
    }
    private var labels:some View {
        let values:[HorizontalLevel] = env.indicatorOutputs.flatMap { $0.horizontalLevels }
        let visible = env.drawings.filter { $0.symbolID == symbol.id && $0.hidden != true }
        return DisclosureGroup("Chart labels") {
            ForEach(env.findings) { finding in
                Button("\(finding.title) · \(Study.price(finding.price))") { pin([finding.price]) }
            }
            ForEach(values.indices,id:\.self) { i in
                let level = values[i]
                Button("\(level.label) · \(Study.price(level.price))") { pin([level.price]) }
            }
            ForEach(visible) { item in
                Button(item.type == .textAnnotation ? item.text:item.type.rawValue) {
                    env.selectDrawing(item)
                    dismiss()
                }
            }
        }
    }
    @ViewBuilder private var detail:some View {
        if compare {
            let compared:[ChartReading] = periods.compactMap { readings[$0] }
            Text(IntervalDesk.agreement(compared)).font(Desk.heading)
            ForEach(0..<periods.count,id:\.self) { i in interval(i) }
        } else if let row = current {
            Section(row.stamp) {
                if !row.levels.isEmpty {
                    levelsRow(row)
                    Button("Highlight both levels") { pin(row.levels) }
                }
                Text(row.text).font(Desk.body).lineSpacing(3).textSelection(.enabled)
            }.listRowBackground(Desk.menuCard)
            labels
        } else { ProgressView("Checking closed candles") }
    }
    private var selection:String { "\(symbol.id)-\(tf.rawValue)-\(env.isLoadingChart)" }
    private var comparison:String { "\(symbol.id)-\(periods.map(\.rawValue).joined())-\(compare)" }
    private func refresh() async {
        current = nil
        guard !env.isLoadingChart else { return }
        let rows = Array(env.candles.suffix(301))
        let market = symbol
        let period = tf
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
    private func compareIntervals() async {
        readings = [:]
        guard compare else { return }
        for period in periods {
            let value = await IntervalDesk.shared.read(symbol,period)
            guard !Task.isCancelled else { return }
            readings[period] = value
        }
    }
    var body:some View {
        NavigationStack {
            List {
                header
                detail
            }.deskList().deskTitle("Smart analysis")
                .toolbar { Button("Done") { dismiss() } }
                .task(id:selection) { await refresh() }
                .task(id:comparison) { await compareIntervals() }
        }
    }
}
