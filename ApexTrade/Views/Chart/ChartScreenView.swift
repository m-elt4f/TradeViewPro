import SwiftUI

struct ChartScreenView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.colorScheme) private var colorScheme
    @State private var showIndicators = false
    @State private var showDrawingTools = false
    @State private var showSymbolPicker = false
    @State private var showLayoutMenu = false
    @State private var showAnalysisSheet = false
    @State private var showSaveLayoutAlert = false
    @State private var layoutNameInput = ""
    @State private var isFullscreen = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                if !isFullscreen {
                    headerCard
                    timeframeBar
                }

                // Main Chart Card with Drawing Overlay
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
                .padding(.horizontal, isFullscreen ? 4 : 12)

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
        let quote = env.quotes[env.selectedSymbol.id]
        return HStack(spacing: 12) {
            Button { showSymbolPicker = true } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(env.selectedSymbol.ticker)
                            .font(.headline.weight(.bold))
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(env.dataFreshness.badgeText)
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

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(quote.map { PriceFormatter.format($0.price, precision: env.selectedSymbol.pricePrecision) } ?? "—")
                    .font(.headline.monospacedDigit().weight(.bold))
                if let q = quote {
                    Text(PriceFormatter.signedPercent(q.changePercent))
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
                ForEach(Timeframe.allCases) { tf in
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

    private var chartCanvas: some View {
        @Bindable var env = env
        let bounds = env.visiblePriceBounds
        return ZStack {
            ChartWebView(
                candles: env.candles,
                indicators: env.indicatorOutputs,
                chartType: env.chartType,
                precision: env.selectedSymbol.pricePrecision,
                livePriceTick: env.livePriceTick,
                isDarkMode: colorScheme == .dark
            )
            NativeDrawingOverlay(
                symbolID: env.selectedSymbol.id,
                drawings: $env.drawings,
                activeTool: $env.activeDrawingTool,
                selectedDrawingID: $env.selectedDrawingID,
                minPrice: bounds.min,
                maxPrice: bounds.max,
                onCommit: { env.persistDrawings() }
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var bottomToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(ChartType.allCases) { type in
                        Button {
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

                Button { showDrawingTools = true } label: {
                    Label(env.activeDrawingTool?.rawValue ?? "Draw", systemImage: "pencil.and.ruler")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .liquidGlassPill(isActive: env.activeDrawingTool != nil)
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
                        Button(mode.rawValue) { env.layoutMode = mode }
                    }
                    Divider()
                    Toggle("Sync Charts", isOn: Binding(get: { env.isSynchronized }, set: { env.isSynchronized = $0 }))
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
        case .delayed: return LiquidGlassTheme.warning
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
        SymbolCatalog.defaults.filter { sym in
            let matchesCat = selectedCategory == nil || sym.assetClass == selectedCategory
            let matchesQuery = query.isEmpty
                || sym.ticker.localizedCaseInsensitiveContains(query)
                || sym.displayName.localizedCaseInsensitiveContains(query)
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
                    Image(systemName: sym.assetClass.symbolIcon)
                        .foregroundStyle(LiquidGlassTheme.accent)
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
                        Text("LIVE FREE").font(.system(size: 9, weight: .bold))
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
