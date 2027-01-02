import SwiftUI

struct FlowView: View {
    @Environment(AppEnvironment.self) var env
    @Environment(\.dismiss) private var dismiss
    let visible: [Candle]
    @State private var section = "Profile"
    @State private var range = "Visible"
    @State private var length = 100
    @State private var tpo = false
    @State private var book: [PriceLevel] = []
    @State private var factor = 1.0
    @State private var fixed: [Candle] = []
    @State private var offset = 0

    private var bars: [Candle] {
        switch range {
        case "Visible": return visible
        case "Session":
            guard let date = fixed.last?.timestamp else { return [] }
            let start = History.bucket(date,.d1)
            return fixed.filter { $0.timestamp >= start }
        default: return Array(fixed.dropLast(min(offset,fixed.count)).suffix(length))
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("Feed",selection:$section) {
                    ForEach(["Profile","Footprint","Trades","Depth"],id:\.self) { Text($0) }
                }.pickerStyle(.segmented)
                if section == "Profile" { profile }
                else if env.selectedSymbol.provider.requiresAPIKey {
                    Text("Trade-level feeds are available only for supported crypto pairs.")
                } else if section == "Depth" {
                    Section(env.selectedSymbol.provider == .kraken ? "Resting orders • 5 s snapshots" : "Resting orders • WebSocket") {
                        if book.isEmpty { Text("Waiting for fresh depth…") }
                        let peak = book.map { $0.buy+$0.sell }.max() ?? 1
                        ForEach(book) { level in
                            HStack {
                                Text(price(level.price))
                                Spacer()
                                Text(PriceFormatter.compactVolume(level.buy+level.sell))
                            }.font(.caption.monospacedDigit())
                            .listRowBackground(GeometryReader { geo in
                                (level.buy > 0 ? Color.green : .red).opacity(0.25)
                                    .frame(width:geo.size.width*(level.buy+level.sell)/max(1e-12,peak))
                            })
                        }
                    }
                } else { trades }
            }.deskList()
            .navigationTitle(env.selectedSymbol.ticker + " · Flow")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .onAppear { fixed = env.candles }
            .onChange(of:env.selectedSymbol.id) { dismiss() }
            .task(id:section + env.selectedSymbol.id) {
                guard section == "Depth", !env.selectedSymbol.provider.requiresAPIKey else { return }
                book = []
                let feed = Book(), sym = env.selectedSymbol
                let worker = Task { await feed.stream(sym) }
                defer { worker.cancel() }
                while !Task.isCancelled {
                    book = await feed.levels()
                    try? await Task.sleep(for:.milliseconds(500))
                }
            }
        }
    }

    private func price(_ p: Double) -> String { PriceFormatter.format(p,precision:env.selectedSymbol.pricePrecision) }

    @ViewBuilder var profile: some View {
        let sample = bars
        let profile = Profile(sample,tpo:tpo)
        Section("OHLC estimates • \(sample.count) bars") {
            Picker("Range",selection:$range) {
                ForEach(["Visible","Fixed","Session"],id:\.self) { Text($0) }
            }
            if range == "Fixed" {
                Stepper("Length \(length)",value:$length,in:10...40000,step:10)
                Stepper("End \(offset) bars ago",value:$offset,in:0...max(1,fixed.count-1))
            }
            Toggle("Market profile • TPO",isOn:$tpo)
            Text("Snapshot at opening. Session starts at UTC midnight. Each bar contributes one TPO per touched bin. Volume is spread equally across those bins. The value area grows from the busiest bin to 70% of the total.").font(.caption)
            if !profile.rows.isEmpty && (tpo || profile.rows.contains(where: { $0.volume > 0 })) {
                Text("POC \(price(profile.rows[profile.point].price)) · VAH \(price(profile.rows[profile.upper].price)) · VAL \(price(profile.rows[profile.lower].price))").font(.caption.bold())
                let peak = profile.rows[profile.point]
                ForEach(profile.rows.reversed()) { bin in
                    let amount = tpo ? Double(bin.periods) : bin.volume
                    let scale = tpo ? Double(peak.periods) : peak.volume
                    HStack {
                        Text(price(bin.price)).frame(width:95,alignment:.leading)
                        GeometryReader { geo in
                            Capsule().fill(bin.id == profile.point ? Color.orange : .cyan.opacity(0.6))
                                .frame(width:geo.size.width*amount/max(1e-12,scale))
                        }.frame(height:9)
                        Text(PriceFormatter.compactVolume(amount))
                    }.font(.caption.monospacedDigit())
                }
            } else { Text("No profile data for this range.") }
        }
    }

    @ViewBuilder var trades: some View {
        let events = env.tape
        let delta = events.reduce(0.0) { $0 + ($1.buy ? $1.size : -$1.size) }
        Section("Observed trades • \(events.count) prints") {
            if !events.isEmpty { Text("Window CVD \(PriceFormatter.format(delta,precision:5))").font(.headline) }
            else { Text("Waiting for trades…") }
            Text("Taker buys minus sells across retained prints only. The sample rolls at 2,000 trades and may have gaps during disconnects.").font(.caption)
            if section == "Trades" {
                ForEach(events.suffix(80).reversed()) { t in
                    HStack {
                        Text(t.time.formatted(date:.omitted,time:.standard))
                        Spacer()
                        Text(price(t.price))
                        Text(PriceFormatter.format(t.size,precision:5)).foregroundStyle(t.buy ? .green : .red)
                    }.font(.caption.monospacedDigit())
                }
            } else {
                let step = pow(10.0,-Double(env.selectedSymbol.pricePrecision))*factor
                Picker("Bin width",selection:$factor) {
                    ForEach([1.0,10,100,1000,10000],id:\.self) { Text("\(Int($0)) × price unit") }
                }
                Text("Price · seller / buyer volume · delta · imbalance").font(.caption)
                ForEach(PriceLevel.footprint(events,step:step)) { level in
                    HStack {
                        Text(price(level.price))
                        Spacer()
                        Text(String(format:"%.5g / %.5g",level.sell,level.buy))
                        Text(String(format:"%+.4g  %+.0f%%",level.delta,level.imbalance))
                            .foregroundStyle(level.delta >= 0 ? .green : .red)
                    }.font(.caption.monospacedDigit()).minimumScaleFactor(0.65)
                }
            }
        }
    }
}
