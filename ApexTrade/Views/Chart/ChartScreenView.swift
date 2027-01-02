import SwiftUI

struct ChartScreenView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.colorScheme) private var colorScheme
    @State private var showIndicators = false
    @State private var showDrawingTools = false
    @State private var showSymbolPicker = false
    @AppStorage("patterns") private var showPatterns = false
    private var viewport: ChartViewport { env.viewport }
    @State private var quick = false
    @State private var intervals = false
    @State private var more = false
    @State private var afterMore: (() -> Void)?
    @State private var smart = false
    @State private var levels:[Double] = []
    @State private var spread = false
    @State private var showFlow = false
    @State private var showOptions = false
    @State private var practice:PracticeSession?
    @State private var queuedPractice:PracticeSession?
    @State private var multiple = 1
    @State private var ticks = 0
    @State private var box = 0.0
    @State private var export: URL?
    @State private var exportError = ""
    @AppStorage("chart.scale") private var scale = "Linear"
    @AppStorage("chart.up") private var up = "#13BB94"
    @AppStorage("chart.down") private var down = "#F43F5E"
    @State private var showAnalysisSheet = false
    @State private var showSaveLayoutAlert = false
    @State private var layoutNameInput = ""
    @State private var isFullscreen = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 2) {
                if env.layoutMode == .single && (quick || env.selectedDrawingID != nil || env.activeDrawingTool != nil) {
                    HStack(spacing:2) {
                        Button { showDrawingTools = true } label: { Image(systemName:"pencil.and.ruler").frame(width:Desk.target,height:Desk.target) }.accessibilityLabel("Drawing tools")
                        QuickDrawingBar { showDrawingTools = true }
                        Button {
                            env.selectedDrawingID = nil; env.activeDrawingTool = nil; quick = false
                        } label: { Image(systemName:"xmark").frame(width:Desk.target,height:Desk.target) }.accessibilityLabel("Close drawing controls")
                    }.frame(height:44)
                } else {
                    headerCard
                }
                // Reserve a single strip outside the plot so drawing coordinates stay stable.
                ZStack {
                    if env.layoutMode == .single {
                        chartCanvas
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
                                 .font(Desk.title)
                                .foregroundStyle(LiquidGlassTheme.warning)
                            Text(error)
                                 .font(Desk.detail)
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
                .frame(maxWidth:.infinity,maxHeight:.infinity)
            }
            .overlay { ChartAssistant(replay:nil) }
            .fullScreenCover(item:$practice) { session in ReplayPractice(session:session) }
            .onChange(of:env.activeDrawingTool) { if env.activeDrawingTool != nil { quick = false } }
            .navigationBarHidden(true)
            .toolbar(isFullscreen ? .hidden : .visible, for: .tabBar)
            .sheet(isPresented:$intervals) { intervalPicker }
            .sheet(isPresented:$more,onDismiss:{
                let action = afterMore
                afterMore = nil
                action?()
            }) { moreTools }
            .sheet(isPresented:$spread) { SpreadView(primary:env.selectedSymbol,bars:env.candles,timeframe:env.timeframe) }
            .sheet(isPresented:$showFlow) {
                let data = source
                let frame = ChartFrame(data,viewport.value,CGSize(width:400,height:600),scale,oscillator:false)
                FlowView(visible:Array(frame.rows))
            }
            .sheet(isPresented:$showOptions,onDismiss:openPractice) { options.deskMenu() }
            .onChange(of:env.selectedSymbol.id + env.timeframe.rawValue) { reset() }
            .sheet(isPresented: $showIndicators) { IndicatorPickerView().deskMenu() }
            .sheet(isPresented: $showDrawingTools) { DrawingToolbarView().deskMenu() }
            .sheet(isPresented: $showSymbolPicker) { symbolSearchSheet.deskMenu() }
            .sheet(isPresented: $showAnalysisSheet) {
                technicalSummarySheet.deskMenu().onAppear { env.showingSignals = true; env.recomputeIndicators() }
                    .onDisappear { env.showingSignals = false }
            }
            .sheet(isPresented:$smart) { SmartAnalysis(levels:$levels).deskMenu() }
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
        let quote = env.rowQuote(env.selectedSymbol)
        let lastPrice = quote?.price ?? env.livePriceTick?.price ?? env.candles.last?.close
        let price = lastPrice
        return HStack(spacing:1) {
            Button { showSymbolPicker = true } label: {
                VStack(alignment:.leading,spacing:2) {
                    HStack(spacing:3) {
                        Text(env.selectedSymbol.ticker).font(Desk.action).minimumScaleFactor(0.7)
                        Image(systemName:"chevron.down").font(.system(size:8,weight:.heavy))
                    }
                    HStack(spacing:3) {
                        Text(env.selectedSymbol.exchange).foregroundStyle(.secondary)
                        TimelineView(.periodic(from:.now,by:10)) { tick in
                            Text(badge(at:tick.date)).foregroundStyle(freshnessColor)
                        }
                    }.font(Desk.badge).minimumScaleFactor(0.65)
                }.frame(minWidth:66,idealWidth:90,maxWidth:90,minHeight:44,alignment:.leading).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("chart.symbol")
            .contextMenu {
                Button("Jump to latest candle",systemImage:"forward.end") {
                    var next = viewport.value
                    next.pan(0,data:env.candles)
                    viewport.value = next
                }
                Button("Add to Favorites") {
                    let id = env.selectedSymbol.id
                    if let i = env.watchlists.firstIndex(where:{ $0.name == "Favorites" }) {
                        if !env.watchlists[i].symbolIDs.contains(id) { env.watchlists[i].symbolIDs.append(id) }
                    } else { env.watchlists.append(Watchlist(name:"Favorites",symbolIDs:[id])) }
                    env.persistWatchlists()
                }
            }

            SessionBadge(symbol:env.selectedSymbol)
            timeframeBar
            Spacer(minLength:0)

            VStack(alignment: .trailing, spacing: 2) {
                Text(price.map { PriceFormatter.format($0,precision:env.selectedSymbol.pricePrecision) } ?? "—")
                     .font(Desk.secondary.monospacedDigit().weight(.bold))
                if let q = quote, q.previousClose > 0 {
                    Text(q.period + " " + PriceFormatter.signedPercent(q.changePercent))
                        .font(Desk.badge.monospacedDigit())
                        .foregroundStyle(q.isPositive ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                }
            }.minimumScaleFactor(0.65).padding(.horizontal,4)
            Button {
                if levels.isEmpty { smart = true } else { levels = [] }
            } label: {
                Image(systemName:levels.isEmpty ? "waveform.path.ecg":"xmark.circle.fill")
                    .frame(width:34,height:44).contentShape(Rectangle())
            }.accessibilityIdentifier("chart.smart").accessibilityLabel(levels.isEmpty ? "Smart analysis":"Clear highlights")
            ChartNews(symbol:env.selectedSymbol)
            if isFullscreen {
                Button { isFullscreen = false } label: {
                    Image(systemName:"arrow.down.right.and.arrow.up.left").frame(width:Desk.target,height:Desk.target)
                }.accessibilityLabel("Exit Fullscreen")
            } else { compactTools }
        }.lineLimit(1).frame(height:44).padding(.horizontal,5)
    }

    private var timeframeBar: some View {
        Button { intervals = true } label: {
            Text(env.timeframe.rawValue).font(Desk.action).frame(minWidth:Desk.target,minHeight:Desk.target).liquidGlassPill()
        }.accessibilityIdentifier("chart.interval").accessibilityLabel(env.timeframe.rawValue).accessibilityValue(env.timeframe.rawValue)
    }

    private var intervalPicker: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns:[GridItem(.adaptive(minimum:76),spacing:10)],spacing:12) {
                    ForEach(Timeframe.allCases.filter { env.selectedSymbol.supports($0) }) { tf in
                        Button {
                            intervals = false
                            let symbol = env.selectedSymbol
                            guard env.timeframe != tf else { return }
                            ChartPreference(symbol,tf).store()
                            Task { await env.loadChart(symbol:symbol,timeframe:tf) }
                        } label: {
                            Text(tf.rawValue).font(Desk.heading.monospacedDigit())
                                .frame(maxWidth:.infinity,minHeight:46)
                                .background(tf == env.timeframe ? Color.cyan.opacity(0.23):Color.primary.opacity(0.06),in:RoundedRectangle(cornerRadius:14))
                        }.accessibilityIdentifier("interval."+tf.rawValue)
                    }
                }.padding()
            }
            .deskTitle("Timeframe")
            .toolbar { Button("Done") { intervals = false } }
        }.deskSurface().deskMenu()
    }

    private func badge(at date: Date) -> String {
        if ticks > 0 { return "\(ticks) ticks" }
        if multiple > 1 { return "\(multiple) × \(env.timeframe.rawValue)" }
        if env.selectedSymbol.sampled {
            guard let q = env.rowQuote(env.selectedSymbol) else { return "OFFLINE" }
            return q.freshness == .cached || date.timeIntervalSince(q.timestamp) > 120 ? "STALE":"SAMPLED"
        }
        if env.dataFreshness == .cached { return "STALE" }
        if !env.selectedSymbol.streams,let last = env.candles.last {
            if MarketDay.session(env.selectedSymbol,date).open == false { return "CLOSED" }
            if date.timeIntervalSince(last.timestamp) > max(env.timeframe.seconds*2,env.selectedSymbol.daily ? 345600:1800) { return "STALE" }
        }
        guard env.dataFreshness == .realTime else { return env.dataFreshness.badgeText }
        guard let stamp = env.livePriceTick?.time else { return env.rowQuote(env.selectedSymbol)?.freshness == .cached ? "STALE":"REST" }
        guard env.connected.contains(env.selectedSymbol.provider) else { return "STALE" }
        return date.timeIntervalSince(stamp) < 60 ? "LIVE" : "STALE"
    }

    private func reset() {
        levels = []; multiple = 1; ticks = 0; export = nil; viewport.value = Viewport()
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
        let bars = env.candles
        return multiple == 1 ? bars : ChartTransformations.aggregate(bars,targetIntervalSeconds:Double(multiple)*env.timeframe.seconds)
    }

    private var chartCanvas: some View {
        let kind: ChartType = env.selectedSymbol.sampled || (env.selectedSymbol.daily && env.timeframe == .d1) ? .line : env.chartType
        let rows = ChartTransformations.display(source,type:kind,box:box)
        let studies = ticks == 0 && multiple == 1 ? env.indicatorOutputs : []
        return NativeChart(data:rows,outputs:studies,type:kind,precision:env.selectedSymbol.pricePrecision,
                           view:Binding(get:{viewport.value},set:{viewport.value = $0}),editable:true,snapSource:multiple == 1 && ticks == 0 && !env.selectedSymbol.sampled && !env.selectedSymbol.daily,levels:levels,findings:showPatterns && ticks == 0 && multiple == 1 ? env.findings : [],group:ticks == 0 ? multiple:0)
            .overlay {
                if env.selectedSymbol.sampled && !rows.isEmpty {
                      Text("Gold API · Sampled while open · No volume or backfill").font(Desk.caption).padding(4).background(.thinMaterial,in:Capsule()).frame(maxHeight:.infinity,alignment:.top).allowsHitTesting(false)
                  }
                  if rows.isEmpty && !env.candles.isEmpty { Text(ticks > 0 ? "Waiting for trades" : "No price reversal yet") }
            }
            .clipped()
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
                    Text("Custom and tick bars use the loaded sample. Studies use standard intervals. Drag the price scale to stretch it. Long press to inspect. Tap to dismiss, pinch to zoom or double tap to reset.").font(Desk.caption)
                    LabeledContent("Box size • 0 for auto") {
                        TextField("Auto",value:$box,format:.number).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                    Picker("Rising",selection:$up) {
                        ForEach(["#13BB94","#38BDF8","#34D399","#FBBF24"],id:\.self) { Text($0).foregroundStyle(Color(hex:$0)) }
                    }
                    Picker("Falling",selection:$down) {
                        ForEach(["#F43F5E","#F59E0B","#C084FC","#818CF8"],id:\.self) { Text($0).foregroundStyle(Color(hex:$0)) }
                    }
                }.listRowBackground(Desk.menuCard)
                Section("History") {
                    if env.selectedSymbol.provider == .coinbase && env.timeframe != .s1 {
                        Button(env.loadingHistory ? "Cancel download" : "Load up to 40,000 bars") { env.toggleHistory() }
                            .disabled(env.candles.isEmpty || env.candles.count >= 40000)
                        if env.loadingHistory { ProgressView() }
                    }
                    if let message = env.lastErrorMessage { Text(message).font(Desk.caption) }
                    Button("Replay practice") { queuedPractice = snapshot(); showOptions = false }.disabled(!canPractice)
                    Text("Choose a starting point before trading. The independent practice ledger ends when you leave. Live alerts and demo orders continue in the background.").font(Desk.caption)
                }.listRowBackground(Desk.menuCard)
                Section("Export source candles") {
                    Button("Prepare CSV") { prepareExport(json:false) }
                    Button("Prepare JSON") { prepareExport(json:true) }
                    if let export { ShareLink(item:export) }
                    if !exportError.isEmpty { Text(exportError) }
                }.disabled(env.candles.isEmpty).listRowBackground(Desk.menuCard)
            }.deskList()
            .deskTitle("Chart controls")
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

    private var canPractice:Bool {
        !env.selectedSymbol.sampled && !env.selectedSymbol.daily && ChartFrame.lowerBound(env.candles,History.bucket(Date(),env.timeframe).timeIntervalSince1970) >= 2
    }
    private func snapshot() -> PracticeSession? {
        let tf = env.timeframe
        let n = ChartFrame.lowerBound(env.candles,History.bucket(Date(),tf).timeIntervalSince1970)
        guard n >= 2 else { return nil }
        return PracticeSession(symbol:env.selectedSymbol,tf:tf,rows:Array(env.candles.prefix(n)),configs:env.activeIndicators.filter(\.isEnabled))
    }
    private func openPractice() { practice = queuedPractice; queuedPractice = nil }

    private var compactTools: some View {
        HStack(spacing:0) {
            Button { env.layoutMode = .single; showDrawingTools = true } label: {
                Image(systemName:"pencil.tip").frame(width:39,height:42).contentShape(Rectangle())
            }.accessibilityLabel("Drawing tools").accessibilityIdentifier("chart.draw")
            Button { showIndicators = true } label: {
                Image(systemName:"function").frame(width:39,height:42).contentShape(Rectangle())
            }.accessibilityLabel("Indicators").accessibilityIdentifier("chart.indicators")
            Button { more = true } label: {
                Image(systemName:"ellipsis").frame(width:39,height:42).contentShape(Rectangle())
            }.accessibilityLabel("More").accessibilityIdentifier("chart.more")
        }.font(Desk.action).liquidGlassPill()
    }

    private func choose(_ action: @escaping () -> Void) {
        afterMore = action
        more = false
    }

    private var moreTools: some View {
        NavigationStack {
            List {
                Section {
                    Button("Chart controls",systemImage:"slider.horizontal.3") { choose { showOptions = true } }
                    Button("Replay practice",systemImage:"backward.end") { choose { practice = snapshot() } }.disabled(!canPractice)
                    Button("Drawing favorites",systemImage:"star") { choose { env.layoutMode = .single; quick = true } }
                    Button("Undo",systemImage:"arrow.uturn.backward") { env.historyStep(redo:false); more = false }.disabled(env.undoStack.isEmpty)
                    Button("Redo",systemImage:"arrow.uturn.forward") { env.historyStep(redo:true); more = false }.disabled(env.redoStack.isEmpty)
                }.listRowBackground(Desk.menuCard)
                Section("Display") {
                    NavigationLink {
                        List(ChartType.allCases) { type in
                            Button(type.rawValue,systemImage:type.iconName) {
                                env.layoutMode = .single; env.chartType = type; more = false
                            }
                        }.deskList().deskTitle("Chart type")
                    } label: { Label(env.chartType.rawValue,systemImage:env.chartType.iconName) }
                    NavigationLink {
                        List {
                            ForEach(MultiChartLayoutMode.allCases) { mode in
                                Button(mode.rawValue) { reset(); env.layoutMode = mode; more = false }
                            }
                            Toggle("Sync Charts",isOn:Binding(get:{ env.isSynchronized },set:{ env.isSynchronized = $0 }))
                            ForEach(env.savedLayouts) { layout in
                                Button(layout.name) { reset(); more = false; Task { await env.restore(layout) } }
                            }
                            Button("Save Layout…") { choose { showSaveLayoutAlert = true } }
                        }.deskList().deskTitle("Layout")
                    } label: { Label("Layout",systemImage:"rectangle.split.2x2") }
                    Button("Fullscreen",systemImage:"arrow.up.left.and.arrow.down.right") { choose { isFullscreen = true } }
                }.listRowBackground(Desk.menuCard)
                Section("Analysis") {
                    Button("Smart analysis",systemImage:"waveform.path.ecg") { choose { smart = true } }
                    Button("Spread…",systemImage:"chart.line.uptrend.xyaxis") { choose { spread = true } }
                    Button("Flow",systemImage:"chart.bar.xaxis") { choose { showFlow = true } }
                    Button("Signals",systemImage:"gauge.with.needle") { choose { showAnalysisSheet = true } }
                }.listRowBackground(Desk.menuCard)
            }.deskList().deskTitle("Chart tools")
             .toolbar { Button("Done") { more = false } }
        }.deskMenu()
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
                    Text("Uses completed candles. Swings need two bars on each side. Tolerance is the larger of 0.2% of close and half the prior 20-bar average range. Shapes are descriptive, with no probability or forecast.").font(Desk.caption)
                    ForEach(env.findings) { finding in
                        DisclosureGroup(finding.title + " · " + PriceFormatter.format(finding.price,precision:env.selectedSymbol.pricePrecision)) {
                            Text(finding.detail).font(Desk.body)
                            Text(finding.time.formatted()).font(Desk.caption)
                        }
                    }
                    DisclosureGroup("Reading the indicators") {
                        Text("RSI compares smoothed gains and losses on a 0–100 scale. MACD measures separation between two exponential averages. ATR measures recent ranges including gaps, without implying direction. A moving average lags turning points. The ratings below summarize rules on the latest sample, including the open bar.").font(Desk.body)
                    }
                }.listRowBackground(Desk.menuCard)
                if let summary = env.technicalSummary {
                    Section("Composite Rating (\(summary.timeframe.rawValue))") {
                        HStack {
                            Text(summary.overallRating.rawValue)
                                .font(Desk.title)
                            Spacer()
                            Text("Buy \(summary.buyCount) • Neutral \(summary.neutralCount) • Sell \(summary.sellCount)")
                                 .font(Desk.caption)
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
                    }.listRowBackground(Desk.menuCard)
                    Section("Indicator Breakdown") {
                        ForEach(summary.signals) { sig in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(sig.name).font(Desk.action)
                                    Text(sig.category).font(Desk.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(sig.valueText).font(Desk.caption.monospacedDigit())
                                Text(sig.action.rawValue)
                                    .font(Desk.badge)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(signalColor(sig.action).opacity(0.2), in: Capsule())
                                    .foregroundStyle(signalColor(sig.action))
                            }
                        }
                    }.listRowBackground(Desk.menuCard)
                } else {
                    ContentUnavailableView(
                        "Insufficient Candles",
                        systemImage: "waveform.path.ecg",
                        description: Text("At least 55 candles are required to compute the composite technical summary.")
                    )
                }
            }.deskList()
            .deskTitle("Technical Analysis")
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
                || (sym.streams && (sym.base + sym.quoteCurrency).localizedCaseInsensitiveContains(query))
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
                        Text(sym.ticker).font(Desk.heading)
                        Text("\(sym.displayName) • \(sym.exchange)").font(Desk.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if sym.provider.requiresAPIKey {
                        Text("API KEY").font(Desk.badge)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.orange.opacity(0.2), in: Capsule())
                            .foregroundStyle(.orange)
                    } else {
                        Text("PUBLIC").font(Desk.badge)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(LiquidGlassTheme.bullish.opacity(0.2), in: Capsule())
                            .foregroundStyle(LiquidGlassTheme.bullish)
                    }
                }
            }
            .buttonStyle(.plain)
        }.deskList()
        .searchable(text: $query, prompt: "Search ticker or asset…")
        .deskTitle("Symbols")
        .toolbar {
            ToolbarItem(placement:.topBarTrailing) {
                Menu(selectedCategory?.rawValue ?? "All markets") {
                    Button("All markets") { selectedCategory = nil }
                    ForEach(AssetClass.allCases) { c in Button(c.rawValue) { selectedCategory = c } }
                }
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
        }
    }
}
