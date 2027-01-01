import SwiftUI

@Observable private final class ChartViewport {
    var value = Viewport()
}

struct ChartScreenView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.colorScheme) private var colorScheme
    @State private var showIndicators = false
    @State private var showDrawingTools = false
    @State private var showSymbolPicker = false
    @AppStorage("patterns") private var showPatterns = false
    @State private var viewport = ChartViewport()
    @State private var spread = false
    @State private var showFlow = false
    @State private var showOptions = false
    @State private var replay: Int?
    @State private var playing = false
    @State private var multiple = 1
    @State private var ticks = 0
    @State private var box = 0.0
    @State private var export: URL?
    @State private var exportError = ""
    @AppStorage("chart.scale") private var scale = "Linear"
    @AppStorage("chart.up") private var up = "#13BB94"
    @AppStorage("chart.down") private var down = "#F43F5E"
    @Environment(\.verticalSizeClass) private var vertical
    @State private var showAnalysisSheet = false
    @State private var showSaveLayoutAlert = false
    @State private var layoutNameInput = ""
    @State private var isFullscreen = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                if !isFullscreen {
                    headerCard
                    if vertical != .compact { timeframeBar }
                }

                if env.layoutMode == .single && !isFullscreen && vertical != .compact {
                    QuickDrawingBar { showDrawingTools = true }.padding(.horizontal,12)
                }

                if isFullscreen {
                    HStack { Text(env.selectedSymbol.ticker); SessionBadge(symbol:env.selectedSymbol); Spacer() }.padding(.horizontal)
                }
                // Main Chart Card with Drawing Overlay
                ZStack {
                    if env.layoutMode == .single {
                        chartCanvas
                            .overlay(alignment:.bottomLeading) {
                                ChartNews(symbol:env.selectedSymbol).padding(.bottom,16)
                            }
                    } else {
                        MultiChartLayoutView(mode: env.layoutMode)
                    }

                    if env.isLoadingChart {
                        ProgressView("Loading \(env.selectedSymbol.ticker)…")
                            .padding(16)
                            .liquidGlassCard(cornerRadius: 16)
                    } else if let error = env.lastErrorMessage, env.candles.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.title2)
                                .foregroundStyle(LiquidGlassTheme.warning)
                            Text(error)
                                .font(.footnote)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.secondary)
                            Button("Retry") {
                                Task { await env.loadChart(symbol: env.selectedSymbol, timeframe: env.timeframe) }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(LiquidGlassTheme.accent)
                        }
                        .padding(20)
                        .liquidGlassCard(cornerRadius: 18)
                        .padding()
                    }
                }
                .liquidGlassCard(cornerRadius: 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay { ChartAssistant(replay:replay) }
                .padding(.horizontal, isFullscreen ? 0 : 4)
                if let replay, env.candles.count > 1 {
                    HStack {
                        Button(playing ? "Pause" : "Play") { playing.toggle() }
                        Slider(value:Binding(get: { Double(min(replay,env.candles.count)) },
                                             set: { self.replay = Int($0) }),in:1...Double(env.candles.count),step:1)
                        Button("+1") { self.replay = min(replay+1,env.candles.count) }
                        Button("End") { playing = false; self.replay = nil }
                    }.padding(.horizontal)
                }

                if !isFullscreen {
                    bottomToolbar
                } else {
                    HStack {
                        Spacer()
                        Button {
                            withAnimation(.spring(duration: 0.25)) { isFullscreen = false }
                        } label: {
                            Label("Exit Fullscreen", systemImage: "arrow.down.right.and.arrow.up.left")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .liquidGlassPill(isActive: true)
                        }
                        .padding(.trailing, 12)
                    }
                }
            }
            .padding(.bottom, 8)
            .navigationBarHidden(true)
            .toolbar(isFullscreen ? .hidden : .visible, for: .tabBar)
            .sheet(isPresented:$spread) { SpreadView(primary:env.selectedSymbol,bars:env.candles,timeframe:env.timeframe) }
            .sheet(isPresented:$showFlow) {
                let data = source
                let frame = ChartFrame(data,viewport.value,CGSize(width:400,height:600),scale,oscillator:false)
                FlowView(visible:Array(frame.rows))
            }
            .sheet(isPresented:$showOptions) { options }
            .onChange(of:env.selectedSymbol.id + env.timeframe.rawValue) { reset() }
            .task(id:playing) {
                while playing, let n = replay, n < env.candles.count {
                    try? await Task.sleep(for:.milliseconds(450))
                    guard !Task.isCancelled else { return }
                    replay = n+1
                }
                playing = false
            }
            .sheet(isPresented: $showIndicators) { IndicatorPickerView() }
            .sheet(isPresented: $showDrawingTools) { DrawingToolbarView() }
            .sheet(isPresented: $showSymbolPicker) { symbolSearchSheet }
            .sheet(isPresented: $showAnalysisSheet) { technicalSummarySheet }
            .alert("Save Chart Layout", isPresented: $showSaveLayoutAlert) {
                TextField("Layout name", text: $layoutNameInput)
                Button("Save") {
                    let name = layoutNameInput.trimmingCharacters(in: .whitespaces)
                    env.saveCurrentLayout(named: name.isEmpty ? "Layout \(env.savedLayouts.count + 1)" : name)
                    layoutNameInput = ""
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private var headerCard: some View {
        let quote = replay == nil ? env.quotes[env.selectedSymbol.id] : nil
        let lastPrice = quote?.price ?? env.livePriceTick?.price ?? env.candles.last?.close
        let price = replay.flatMap { env.candles.prefix($0).last?.close } ?? lastPrice
        return HStack(spacing: 8) {
            Button { showSymbolPicker = true } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        MarketIcon(symbol:env.selectedSymbol,size:22)
                        Text(env.selectedSymbol.ticker)
                            .font(.headline.weight(.bold))
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        TimelineView(.periodic(from:.now,by:10)) { tick in
                            Text(badge(at:tick.date))
                        }
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(freshnessColor.opacity(0.22), in: Capsule())
                            .foregroundStyle(freshnessColor)
                    }
                    Text("\(env.selectedSymbol.displayName) • \(env.selectedSymbol.exchange)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button("Add to Favorites") {
                    let id = env.selectedSymbol.id
                    if let i = env.watchlists.firstIndex(where:{ $0.name == "Favorites" }) {
                        if !env.watchlists[i].symbolIDs.contains(id) { env.watchlists[i].symbolIDs.append(id) }
                    } else { env.watchlists.append(Watchlist(name:"Favorites",symbolIDs:[id])) }
                    env.persistWatchlists()
                }
            }

            SessionBadge(symbol:env.selectedSymbol)
            Spacer(minLength:0)

            VStack(alignment: .trailing, spacing: 2) {
                Text(price.map { PriceFormatter.format($0,precision:env.selectedSymbol.pricePrecision) } ?? "—")
                    .font(.headline.monospacedDigit().weight(.bold))
                if let q = quote {
                    Text(q.period + " " + PriceFormatter.signedPercent(q.changePercent))
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(q.isPositive ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassCard(cornerRadius: 18)
        .padding(.horizontal, 12)
        .padding(.top, 6)
    }

    private var timeframeBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Timeframe.allCases.filter { env.selectedSymbol.supports($0) }) { tf in
                    Button {
                        Task { await env.loadChart(symbol: env.selectedSymbol, timeframe: tf) }
                    } label: {
                        Text(tf.rawValue)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .liquidGlassPill(isActive: env.timeframe == tf)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
        }
    }

    private func badge(at date: Date) -> String {
        if let replay { return "REPLAY \(replay)" }
        if ticks > 0 { return "\(ticks) ticks" }
        if multiple > 1 { return "\(multiple) × \(env.timeframe.rawValue)" }
        guard env.dataFreshness == .realTime else { return env.dataFreshness.badgeText }
        guard let stamp = env.livePriceTick?.time else { return "REST" }
        guard env.connected.contains(env.selectedSymbol.provider) else { return "STALE" }
        return date.timeIntervalSince(stamp) < 60 ? "LIVE" : "STALE"
    }

    private func reset() {
        replay = nil; playing = false; multiple = 1; ticks = 0; export = nil; viewport.value = Viewport()
    }

    private var source: [Candle] {
        if ticks > 0 {
            let prints = env.tape
            return stride(from:0,to:prints.count,by:ticks).map { i in
                let batch = prints[i..<min(i+ticks,prints.count)]
                let prices = batch.map(\.price)
                return Candle(timestamp:prints[i].time,open:prices[0],high:prices.max()!,low:prices.min()!,
                              close:prices.last!,volume:batch.reduce(0) { $0+$1.size })
            }
        }
        let bars = replay.map { Array(env.candles.prefix($0)) } ?? env.candles
        return multiple == 1 ? bars : ChartTransformations.aggregate(bars,targetIntervalSeconds:Double(multiple)*env.timeframe.seconds)
    }

    private var chartCanvas: some View {
        let rows = ChartTransformations.display(source,type:env.chartType,box:box)
        let studies = replay == nil && ticks == 0 && multiple == 1 ? env.indicatorOutputs : []
        return NativeChart(data:rows,outputs:studies,type:env.chartType,precision:env.selectedSymbol.pricePrecision,
                           view:Binding(get:{viewport.value},set:{viewport.value = $0}),editable:true,findings:showPatterns && replay == nil && ticks == 0 && multiple == 1 ? env.findings : [])
            .overlay {
                if rows.isEmpty && !env.candles.isEmpty { Text(ticks > 0 ? "Waiting for trades" : "No price reversal yet") }
            }
            .clipShape(RoundedRectangle(cornerRadius:16))
    }

    private var options: some View {
        NavigationStack {
            Form {
                Section("Chart • \(env.candles.count) source bars") {
                    Picker("Scale",selection:$scale) {
                        ForEach(["Linear","Log","Percent"],id:\.self) { Text($0) }
                    }
                    Button("Reset zoom and intervals") { reset() }
                    Stepper("Group \(multiple) × \(env.timeframe.rawValue)",value:$multiple,in:1...120)
                        .disabled(ticks > 0 || [.M1,.w1].contains(env.timeframe))
                    if !env.selectedSymbol.provider.requiresAPIKey {
                        Stepper(ticks == 0 ? "Tick bars off" : "\(ticks) trades per bar",value:$ticks,in:0...100)
                    }
                    Text("Custom and tick bars use the loaded sample. Studies use standard intervals. Drag the price scale to stretch it. Long press to inspect. Tap to dismiss, pinch to zoom or double tap to reset.").font(.caption)
                    LabeledContent("Box size • 0 for auto") {
                        TextField("Auto",value:$box,format:.number).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                    Picker("Rising",selection:$up) {
                        ForEach(["#13BB94","#38BDF8","#34D399","#FBBF24"],id:\.self) { Text($0).foregroundStyle(Color(hex:$0)) }
                    }
                    Picker("Falling",selection:$down) {
                        ForEach(["#F43F5E","#F59E0B","#C084FC","#818CF8"],id:\.self) { Text($0).foregroundStyle(Color(hex:$0)) }
                    }
                }
                Section("History") {
                    if env.selectedSymbol.provider == .coinbase && env.timeframe != .s1 {
                        Button(env.loadingHistory ? "Cancel download" : "Load up to 40,000 bars") { env.toggleHistory() }
                            .disabled(env.candles.isEmpty || env.candles.count >= 40000)
                        if env.loadingHistory { ProgressView() }
                    }
                    if let message = env.lastErrorMessage { Text(message).font(.caption) }
                    Button("Replay from midpoint") {
                        reset(); env.layoutMode = .single
                        replay = max(1,env.candles.count/2)
                        showOptions = false
                    }.disabled(env.candles.count < 2)
                    Text("Replay changes the chart only. Alerts and paper orders continue using current prices.").font(.caption)
                }
                Section("Export source candles") {
                    Button("Prepare CSV") { prepareExport(json:false) }
                    Button("Prepare JSON") { prepareExport(json:true) }
                    if let export { ShareLink(item:export) }
                    if !exportError.isEmpty { Text(exportError) }
                }.disabled(env.candles.isEmpty)
            }
            .navigationTitle("Chart controls")
            .toolbar { Button("Done") { showOptions = false } }
        }
    }

    private func prepareExport(json: Bool) {
        let rows = env.candles
        let name = env.selectedSymbol.ticker.replacingOccurrences(of:"/",with:"-") + "-" + env.timeframe.rawValue
        export = nil; exportError = ""
        Task {
            do {
                export = try await Task.detached {
                    let url = FileManager.default.temporaryDirectory.appendingPathComponent(name + (json ? ".json" : ".csv"))
                    let data: Data
                    if json {
                        let encoder = JSONEncoder()
                        encoder.dateEncodingStrategy = .iso8601
                        data = try encoder.encode(rows)
                    } else {
                        var csv = "timestamp,open,high,low,close,volume\n"
                        for c in rows { csv += "\(c.timestamp.ISO8601Format()),\(c.open),\(c.high),\(c.low),\(c.close),\(c.volume)\n" }
                        data = Data(csv.utf8)
                    }
                    try data.write(to:url,options:.atomic)
                    return url
                }.value
            } catch { exportError = error.localizedDescription }
        }
    }

    private var bottomToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button { showOptions = true } label: {
                    Image(systemName:"slider.horizontal.3").padding(9).liquidGlassPill()
                }.accessibilityLabel("Chart controls")
                Menu {
                    Button("Spread…") { spread = true }
                    ForEach(ChartType.allCases) { type in
                        Button {
                            env.layoutMode = .single
                            env.chartType = type
                        } label: {
                            Label(type.rawValue, systemImage: type.iconName)
                        }
                    }
                } label: {
                    Label(env.chartType.rawValue, systemImage: env.chartType.iconName)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .liquidGlassPill()
                }

                Button { showIndicators = true } label: {
                    Label("Indicators (\(env.activeIndicators.filter(\.isEnabled).count))", systemImage: "function")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .liquidGlassPill()
                }

                Button { env.layoutMode = .single; showDrawingTools = true } label: {
                    Label(env.activeDrawingTool?.rawValue ?? "Draw", systemImage: "pencil.and.ruler")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .liquidGlassPill(isActive: env.activeDrawingTool != nil)
                }

                Button { showFlow = true } label: {
                    Label("Flow",systemImage:"chart.bar.xaxis").font(.caption.bold()).padding(9).liquidGlassPill()
                }
                Button { showAnalysisSheet = true } label: {
                    Label("Signals", systemImage: "gauge.with.needle")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .liquidGlassPill()
                }

                Menu {
                    ForEach(MultiChartLayoutMode.allCases) { mode in
                        Button(mode.rawValue) { reset(); env.layoutMode = mode }
                    }
                    Divider()
                    Toggle("Sync Charts", isOn: Binding(get: { env.isSynchronized }, set: { env.isSynchronized = $0 }))
                    ForEach(env.savedLayouts) { layout in
                        Button(layout.name) { reset(); Task { await env.restore(layout) } }
                    }
                    Button("Save Layout…") { showSaveLayoutAlert = true }
                } label: {
                    Label("Layout", systemImage: "rectangle.split.2x2")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .liquidGlassPill()
                }

                Button {
                    withAnimation(.spring(duration: 0.25)) { isFullscreen = true }
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.weight(.semibold))
                        .padding(9)
                        .liquidGlassPill()
                }
            }
            .padding(.horizontal, 12)
        }
    }

    private var symbolSearchSheet: some View {
        NavigationStack {
            SymbolSearchSheetContent { symbol in
                showSymbolPicker = false
                Task { await env.loadChart(symbol: symbol, timeframe: env.timeframe) }
            }
        }
    }

    private var technicalSummarySheet: some View {
        NavigationStack {
            List {
                Section("Local guide • rule based") {
                    Toggle("Mark patterns on chart",isOn:$showPatterns)
                    Text("Uses completed candles. Swings need two bars on each side. Tolerance is the larger of 0.2% of close and half the prior 20-bar average range. Shapes are descriptive, with no probability or forecast.").font(.caption)
                    ForEach(env.findings) { finding in
                        DisclosureGroup(finding.title + " · " + PriceFormatter.format(finding.price,precision:env.selectedSymbol.pricePrecision)) {
                            Text(finding.detail).font(.callout)
                            Text(finding.time.formatted()).font(.caption)
                        }
                    }
                    DisclosureGroup("Reading the indicators") {
                        Text("RSI compares smoothed gains and losses on a 0–100 scale. MACD measures separation between two exponential averages. ATR measures recent ranges including gaps, without implying direction. A moving average lags turning points. The ratings below summarize rules on the latest sample, including the open bar.").font(.callout)
                    }
                }
                if let summary = env.technicalSummary {
                    Section("Composite Rating (\(summary.timeframe.rawValue))") {
                        HStack {
                            Text(summary.overallRating.rawValue)
                                .font(.title2.bold())
                            Spacer()
                            Text("Buy \(summary.buyCount) • Neutral \(summary.neutralCount) • Sell \(summary.sellCount)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        HStack {
                            Label("Moving Averages", systemImage: "chart.line.uptrend.xyaxis")
                            Spacer()
                            Text(summary.movingAverageRating.rawValue).bold()
                        }
                        HStack {
                            Label("Oscillators", systemImage: "waveform.path.ecg")
                            Spacer()
                            Text(summary.oscillatorRating.rawValue).bold()
                        }
                    }
                    Section("Indicator Breakdown") {
                        ForEach(summary.signals) { sig in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(sig.name).font(.subheadline.weight(.medium))
                                    Text(sig.category).font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(sig.valueText).font(.caption.monospacedDigit())
                                Text(sig.action.rawValue)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(signalColor(sig.action).opacity(0.2), in: Capsule())
                                    .foregroundStyle(signalColor(sig.action))
                            }
                        }
                    }
                } else {
                    ContentUnavailableView(
                        "Insufficient Candles",
                        systemImage: "waveform.path.ecg",
                        description: Text("At least 55 candles are required to compute the composite technical summary.")
                    )
                }
            }
            .navigationTitle("Technical Analysis")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showAnalysisSheet = false }
                }
            }
        }
    }

    private var freshnessColor: Color {
        switch env.dataFreshness {
        case .realTime: return LiquidGlassTheme.bullish
        case .delayed, .snapshot: return LiquidGlassTheme.warning
        case .cached: return LiquidGlassTheme.accent
        case .unavailable: return LiquidGlassTheme.bearish
        }
    }

    private func signalColor(_ rating: SignalRating) -> Color {
        switch rating {
        case .strongBuy, .buy: return LiquidGlassTheme.bullish
        case .sell, .strongSell: return LiquidGlassTheme.bearish
        case .neutral: return .secondary
        }
    }
}

struct SymbolSearchSheetContent: View {
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var selectedCategory: AssetClass?
    let onSelect: (MarketSymbol) -> Void

    var filtered: [MarketSymbol] {
        SymbolCatalog.searchable.filter { sym in
            let matchesCat = selectedCategory == nil || sym.assetClass == selectedCategory
            let matchesQuery = query.isEmpty
                || sym.ticker.localizedCaseInsensitiveContains(query)
                || sym.displayName.localizedCaseInsensitiveContains(query)
                || sym.exchange.localizedCaseInsensitiveContains(query)
                || (sym.isCrypto && (sym.base + sym.quoteCurrency).localizedCaseInsensitiveContains(query))
            return matchesCat && matchesQuery
        }
    }

    var body: some View {
        List(filtered) { sym in
            Button {
                onSelect(sym)
                dismiss()
            } label: {
                HStack {
                    MarketIcon(symbol:sym)
                    VStack(alignment: .leading) {
                        Text(sym.ticker).font(.headline)
                        Text("\(sym.displayName) • \(sym.exchange)").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if sym.provider.requiresAPIKey {
                        Text("API KEY").font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.orange.opacity(0.2), in: Capsule())
                            .foregroundStyle(.orange)
                    } else {
                        Text("PUBLIC").font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(LiquidGlassTheme.bullish.opacity(0.2), in: Capsule())
                            .foregroundStyle(LiquidGlassTheme.bullish)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .searchable(text: $query, prompt: "Search ticker or asset…")
        .navigationTitle("Symbols")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
        }
    }
}
