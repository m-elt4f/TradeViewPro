import SwiftUI
import Observation

@Observable final class QuoteCell {
    var value: MarketQuote?
}

struct ChartPreference: Equatable {
    let symbol: MarketSymbol
    let timeframe: Timeframe
    init(_ symbol: MarketSymbol,_ interval: Timeframe) {
        self.symbol = symbol
        timeframe = symbol.supports(interval) ? interval:(symbol.daily ? .d1:.m1)
    }
    func store(in defaults: UserDefaults = .standard) {
        defaults.set(["market":symbol.id,"interval":timeframe.rawValue],forKey:"chart.selection")
    }
    static func restore(from defaults: UserDefaults = .standard) -> Self? {
        guard let record = defaults.dictionary(forKey:"chart.selection") as? [String:String],
              let id = record["market"],let symbol = SymbolCatalog.symbol(forID:id),
              let raw = record["interval"],let tf = Timeframe(rawValue:raw) else { return nil }
        return Self(symbol,tf)
    }
}

@Observable final class ChartViewport {
    var value = Viewport()
}

/// Central @Observable application store wired into SwiftUI environment.
/// Manages watchlists, chart layouts, indicators, drawings, alerts, paper trading, journal, and theme state.
@MainActor
@Observable
final class AppEnvironment {
    // Appearance
    var preferredScheme: String = "dark" // system | dark | light

    // Active Chart State
    var selectedSymbol: MarketSymbol = SymbolCatalog.usd[0]
    var timeframe: Timeframe = .h1
    let viewport = ChartViewport()
    let chartThread = ChartThread()
    var chartType: ChartType = .candlestick {
        didSet { UserDefaults.standard.set(chartType.rawValue,forKey:"chart.kind") }
    }
    var candles: [Candle] = []
    var dataFreshness: DataFreshness = .unavailable
    var lastErrorMessage: String?
    var isLoadingChart: Bool = false
    var livePriceTick: (price: Double, time: Date)?

    // Multi-Chart Layouts
    var layoutMode: MultiChartLayoutMode = .single
    var isSynchronized: Bool = true
    var savedLayouts: [SavedChartLayout] = []

    // Indicators & Templates
    @ObservationIgnored private let indicatorDefaults: UserDefaults
    var activeIndicators: [IndicatorConfig] {
        didSet {
            if let bytes = try? JSONEncoder().encode(activeIndicators) {
                indicatorDefaults.set(bytes,forKey:"chart.indicators.v1")
            }
        }
    }
    private var completedStudyBar:Date?
    var indicatorOutputs: [IndicatorOutput] = []
    var indicatorTemplates: [IndicatorTemplate] = []
    var findings: [Finding] = []
    var showingSignals = false
    private var venueLocked = false
    var technicalSummary: TechnicalAnalysisSummary?

    // Drawings
    var drawings: [DrawingObject] = []
    var activeDrawingTool: DrawingToolType?
    var selectedDrawingID: UUID?

    var penColor = "#38BDF8"
    var penWidth = 2.1
    var penOpacity = 0.96
    var penStyle: InkStyle = .solid
    var penText = "Note"
    var undoStack: [[DrawingObject]] = []
    var redoStack: [[DrawingObject]] = []
    var paneIDs: [Int:String] = [:]

    func selectDrawing(_ item: DrawingObject) {
        activeDrawingTool = nil
        selectedDrawingID = item.id
        penColor = item.colorHex
        penWidth = item.lineWidth
        penOpacity = item.opacity
        penStyle = item.inkStyle ?? .solid
        penText = item.text
    }

    func historyStep(redo: Bool) {
        if redo {
            guard let items = redoStack.popLast() else { return }
            undoStack.append(drawings); drawings = items
        } else {
            guard let items = undoStack.popLast() else { return }
            redoStack.append(drawings); drawings = items
        }
        activeDrawingTool = nil
        selectedDrawingID = nil
        persistDrawings()
    }

    func recordDrawingChange(_ old: [DrawingObject]) {
        guard old != drawings else { return }
        undoStack.append(old)
        if undoStack.count > 50 { undoStack.removeFirst() }
        redoStack = []
        persistDrawings()
    }

    func editDrawings(_ change: (inout [DrawingObject]) -> Void) {
        let old = drawings
        change(&drawings)
        recordDrawingChange(old)
    }

    func paneSymbol(_ i: Int) -> MarketSymbol {
        if i == 0 { return selectedSymbol }
        if let id = paneIDs[i], let s = SymbolCatalog.symbol(forID:id) { return s }
        let others = SymbolCatalog.defaults.filter { $0.provider == .coinbase && $0.id != selectedSymbol.id }
        return others[(i-1) % others.count]
    }

    func restore(_ layout: SavedChartLayout) async {
        guard let first = layout.panes.first, let symbol = SymbolCatalog.symbol(forID:first.symbolID) else { return }
        layoutMode = layout.layoutMode
        isSynchronized = layout.isSynchronized
        paneIDs = Dictionary(uniqueKeysWithValues:layout.panes.indices.map { ($0,layout.panes[$0].symbolID) })
        activeIndicators = first.indicators
        chartType = first.chartType
        await loadChart(symbol:symbol,timeframe:first.timeframe)
    }

    // Watchlists & Quotes
    var watchlists: [Watchlist] = [
        Watchlist(name:"Favorites",symbolIDs:[SymbolCatalog.usd[0].id,SymbolCatalog.usd[1].id]),
        Watchlist(name: "Core Markets", symbolIDs: [
            SymbolCatalog.usd[0].id, SymbolCatalog.usd[1].id, SymbolCatalog.usd[2].id,
            SymbolCatalog.traditional[0].id, SymbolCatalog.traditional[1].id,
            SymbolCatalog.traditional[6].id, SymbolCatalog.traditional[12].id
        ]),
        Watchlist(name: "Crypto Majors", symbolIDs: SymbolCatalog.defaults.filter { $0.assetClass == .crypto || $0.assetClass == .altcoin }.map(\.id))
    ]
    var activeWatchlistIndex: Int = 0
    var recentSymbolIDs: [String] = []
    private let quoteCells = Dictionary(uniqueKeysWithValues:SymbolCatalog.searchable.map { ($0.id,QuoteCell()) })
    var hasStockKey = APIConfiguration.hasTwelveDataKey
    var quotes: [String: MarketQuote] = [:] {
        didSet {
            for (id,q) in quotes where q != oldValue[id] { quoteCells[id]?.value = q }
            for id in oldValue.keys where quotes[id] == nil { quoteCells[id]?.value = nil }
        }
    }
    func rowQuote(_ symbol: MarketSymbol) -> MarketQuote? {
        guard let cell = quoteCells[symbol.id] else { return displayQuote(symbol) }
        let q = cell.value
        if let q,q.freshness == .realTime { return q }
        guard let other = symbol.alternate,let alt = quoteCells[other.id]?.value,alt.freshness != .cached else { return q }
        return q == nil || q?.freshness == .cached || (!connected.contains(symbol.provider) && alt.freshness == .realTime) ? alt:q
    }
    func positionMarks() -> [String:Double] {
        var result = [String:Double]()
        for position in paperEngine.positions { result[position.symbolID] = quoteCells[position.symbolID]?.value?.price }
        return result
    }

    // Alerts
    var alertRules: [PriceAlertRule] = []
    var alertHistory: [AlertTriggerEvent] = []

    // Paper Trading
    var paperEngine = PaperTradingEngine(account: PaperAccount(feeBps:5,slippageBps:2))
    var paperReady = false

    // Journal, News, Calendar
    var journalEntries: [JournalEntry] = []
    var newsArticles: [MarketNewsArticle] = []
    var economicEvents: [EconomicCalendarEvent] = []

    // Persistence Keys
    private enum Keys {
        static let watchlists = "watchlists"
        static let recents = "recent_symbols"
        static let layouts = "saved_layouts"
        static let templates = "indicator_templates"
        static let drawings = "drawings"
        static let alerts = "alert_rules"
        static let alertHistory = "alert_history"
        static let paperAccount = "paper_account"
        static let paperOrders = "paper_orders"
        static let paperPositions = "paper_positions"
        static let closedTrades = "paper_closed_trades"
        static let journal = "journal_entries"
        static let theme = "preferred_scheme"
    }

    init(automatic: Bool = true, indicatorDefaults: UserDefaults = .standard) {
        self.indicatorDefaults = indicatorDefaults
        activeIndicators = indicatorDefaults.data(forKey:"chart.indicators.v1").flatMap {
            try? JSONDecoder().decode([IndicatorConfig].self,from:$0)
        } ?? [IndicatorConfig(type:.ema),IndicatorConfig(type:.rsi)]
        if let selection = ChartPreference.restore() {
            selectedSymbol = selection.symbol
            timeframe = selection.timeframe
        }
        if let kind = UserDefaults.standard.string(forKey:"chart.kind"),let chart = ChartType(rawValue:kind) { chartType = chart }
        if automatic { Task { await bootstrap() } }
    }

    func bootstrap() async {
        if let saved: String = await LocalStore.shared.load(String.self, key: Keys.theme) {
            preferredScheme = saved
        }
        if let wl: [Watchlist] = await LocalStore.shared.load([Watchlist].self, key: Keys.watchlists), !wl.isEmpty {
            watchlists = wl.map { item in
                var updated = item
                updated.symbolIDs = SymbolCatalog.migrated(item.symbolIDs)
                return updated
            }
            if wl != watchlists { persistWatchlists() }
        }
        if let rec: [String] = await LocalStore.shared.load([String].self, key: Keys.recents) {
            recentSymbolIDs = SymbolCatalog.migrated(rec)
        }
        if let lay: [SavedChartLayout] = await LocalStore.shared.load([SavedChartLayout].self, key: Keys.layouts) {
            savedLayouts = lay
        }
        if let tmpl: [IndicatorTemplate] = await LocalStore.shared.load([IndicatorTemplate].self, key: Keys.templates) {
            indicatorTemplates = tmpl
        }
        if let drw: [DrawingObject] = await LocalStore.shared.load([DrawingObject].self, key: Keys.drawings) {
            drawings = drw.map { item in
                var updated = item
                updated.symbolID = SymbolCatalog.symbol(forID:item.symbolID)?.id ?? item.symbolID
                return updated
            }
        }
        if let rules: [PriceAlertRule] = await LocalStore.shared.load([PriceAlertRule].self, key: Keys.alerts) {
            alertRules = rules
        }
        if let hist: [AlertTriggerEvent] = await LocalStore.shared.load([AlertTriggerEvent].self, key: Keys.alertHistory) {
            alertHistory = hist
        }
        if let acct: PaperAccount = await LocalStore.shared.load(PaperAccount.self, key: Keys.paperAccount) {
            paperEngine.account = acct
        }
        if let ord: [PaperOrder] = await LocalStore.shared.load([PaperOrder].self, key: Keys.paperOrders) {
            paperEngine.openOrders = ord
        }
        if let pos: [PaperPosition] = await LocalStore.shared.load([PaperPosition].self, key: Keys.paperPositions) {
            paperEngine.positions = pos
        }
        if let cls: [ClosedTradeRecord] = await LocalStore.shared.load([ClosedTradeRecord].self, key: Keys.closedTrades) {
            paperEngine.closedTrades = cls
        }
        if let jrn: [JournalEntry] = await LocalStore.shared.load([JournalEntry].self, key: Keys.journal) {
            journalEntries = jrn
        }

        if let state = await LocalStore.shared.load(PaperTradingEngine.self,key:"paper_v2") { paperEngine = state }
        paperReady = true
        if !isLoadingChart && candles.isEmpty {
            if ChartPreference.restore() == nil, let id = recentSymbolIDs.first, let symbol = SymbolCatalog.symbol(forID:id) { selectedSymbol = symbol }
            await loadChart(symbol:selectedSymbol,timeframe:timeframe)
        }
    }

    // MARK: - Chart Loading & Live Streaming

    private var requestID = UUID()
    @ObservationIgnored private var board = QuoteBoard()
    @ObservationIgnored private var lastChartCheck = Date()
    @ObservationIgnored private var chartGeneration: Int?
    @ObservationIgnored private var chartThrough = Date.distantPast
    @ObservationIgnored private var nextAnalysis = Date()
    @ObservationIgnored private var needsHistory = false
    private var pricesOnly: [String:Double] = [:]
    var connected = Set<DataProviderID>()
    var feedGenerations: [DataProviderID:Int] = [:]
    var attemptedSnapshots = Set<DataProviderID>()

    func displayQuote(_ symbol: MarketSymbol) -> MarketQuote? {
        QuoteBoard.display(symbol,quotes:quotes,connected:connected)
    }

    func displaySymbol(_ symbol: MarketSymbol) -> MarketSymbol {
        if let q = displayQuote(symbol), let source = SymbolCatalog.symbol(forID:q.symbolID) { return source }
        return symbol.routes.first { pricesOnly[$0.id] != nil } ?? symbol
    }

    func quotePlaceholder(_ symbol: MarketSymbol) -> String {
        if !symbol.streams { return symbol.daily || symbol.sampled || hasStockKey ? "Unavailable" : "Optional key" }
        for route in symbol.routes {
            if let price = pricesOnly[route.id] {
                return route.exchange + " · " + PriceFormatter.format(price,precision:route.pricePrecision)
            }
        }
        return symbol.routes.allSatisfy { attemptedSnapshots.contains($0.provider) } ? "Unavailable" : "Loading…"
    }

    func stopWork() {
        historyTask?.cancel()
        analysisTask?.cancel()
    }

    func runMarketFeeds() async {
        async let coinbase: Void = TradeHub.shared.run(.coinbase)
        async let kraken: Void = TradeHub.shared.run(.kraken)
        async let stats: Void = refreshSnapshots(.coinbase)
        async let tickers: Void = refreshSnapshots(.kraken)
        async let metals: Void = refreshMetals()
        async let rates: Void = refreshRates()
        async let recovery: Void = recoverChart()
        while !Task.isCancelled {
            let batch = await TradeHub.shared.drain()
            if Task.isCancelled { break }
            publish(batch)
            try? await Task.sleep(for:.milliseconds(200))
        }
        _ = await (coinbase,kraken,stats,tickers,metals,rates,recovery)
    }

    private func refreshMetals() async {
        while !Task.isCancelled {
            for s in SymbolCatalog.metals {
                guard !Task.isCancelled else { return }
                if let q = try? await MarketDataManager.shared.fetchQuote(symbol:s) {
                    quotes[s.id] = q
                    if selectedSymbol == s,!isLoadingChart {
                        let id = requestID
                        if let result = try? await MarketDataManager.shared.fetchCandles(symbol:s,timeframe:timeframe),
                           requestID == id,!Task.isCancelled { install(result,generation:nil) }
                        else if requestID == id { dataFreshness = .cached }
                    }
                }
                try? await Task.sleep(for:.seconds(2))
            }
            try? await Task.sleep(for:.seconds(30))
        }
    }

    private func refreshRates() async {
        while !Task.isCancelled {
            for symbol in SymbolCatalog.observations {
                if Task.isCancelled { return }
                if let q = try? await MarketDataManager.shared.fetchQuote(symbol:symbol) { quotes[symbol.id] = q }
            }
            try? await Task.sleep(for:.seconds(3600))
        }
    }

    private func refreshSnapshots(_ venue: DataProviderID) async {
        while !Task.isCancelled {
            let result = try? await QuoteSnapshots.fetch(venue)
            if Task.isCancelled { return }
            if let result { board.seed(result) }
            if !attemptedSnapshots.contains(venue) { attemptedSnapshots.insert(venue) }
            try? await Task.sleep(for:.seconds(result == nil ? 20 : 45))
        }
    }

    private func publish(_ batch: TradeHub.Batch) {
        let now = Date()
        if connected != batch.connected { connected = batch.connected }
        if feedGenerations != batch.generations { feedGenerations = batch.generations }
        board.merge(batch.trades.compactMapValues { $0.last })
        let current = board.values(connected:batch.connected,now:now)
        let partial = board.pricesOnly(connected:batch.connected,now:now)
        if pricesOnly != partial { pricesOnly = partial }
        var next = quotes
        for (id,q) in current { next[id] = q }
        if quotes != next { quotes = next }

        let id = selectedSymbol.id
        if !isLoadingChart, let incoming = batch.trades[id] {
            let prints = incoming.filter { $0.time > chartThrough && abs($0.time.timeIntervalSince(now)) < 60 }
            if let last = prints.last {
                livePriceTick = (last.price,last.time)
                tape.append(contentsOf:prints)
                if tape.count > 2000 { tape.removeFirst(tape.count-2000) }
                apply(prints,to:&candles,timeframe:timeframe)
                if dataFreshness != .realTime { dataFreshness = .realTime }
                if now >= nextAnalysis {
                    recomputeIndicators(tick:true)
                    nextAnalysis = now.addingTimeInterval(candles.count > 5000 ? 5 : 1)
                }
            }
        }

        // Process all price crossings in the batch, including markets outside the visible list.
        let tracked = monitored(alertRules.filter(\.isEnabled))
        for key in tracked {
            guard let q = current[key], let trades = batch.trades[key] else { continue }
            for trade in trades where abs(now.timeIntervalSince(trade.time)) < 60 {
                evaluateAlertsAndPaperOrders(for:q.updating(price:trade.price,time:trade.time))
            }
        }
    }

    private func apply(_ prints: [TradePrint], to bars: inout [Candle], timeframe: Timeframe) {
        for trade in prints { History.apply(trade,to:&bars,timeframe:timeframe) }
    }

    // Backfill a missed interval after resume/reconnect. A venue switch always replaces the full series.
    private func recoverChart() async {
        while !Task.isCancelled {
            try? await Task.sleep(for:.seconds(5))
            guard !Task.isCancelled, !isLoadingChart, !loadingHistory, selectedSymbol.streams else { continue }
            let symbol = selectedSymbol, token = requestID, tf = timeframe
            let generation = await TradeHub.shared.revision(symbol.provider)
            guard token == requestID else { continue }
            let reconnect = generation != nil && generation != chartGeneration
            let elapsed = -lastChartCheck.timeIntervalSinceNow
            guard (reconnect && elapsed > 4) || (elapsed > 15 && (generation == nil || needsHistory)) else { continue }
            lastChartCheck = Date()
            var target = symbol
            if !venueLocked,generation == nil, let other = symbol.alternate,
               await TradeHub.shared.revision(other.provider) != nil { target = other }
            guard token == requestID else { continue }
            if let result = try? await MarketDataManager.shared.fetchCandles(symbol:target,timeframe:tf,fallback:!venueLocked),
               token == requestID, !Task.isCancelled, result.freshness != .cached {
                let resolvedGeneration = await TradeHub.shared.revision(result.symbol.provider)
                guard token == requestID else { continue }
                install(result,generation:resolvedGeneration)
            } else if token == requestID && generation == nil {
                dataFreshness = candles.isEmpty ? .unavailable : .cached
            }
        }
    }

    private func install(_ result: MarketDataManager.HistoryResult, generation: Int?) {
        if selectedSymbol.id != result.symbol.id || chartGeneration != generation {
            tape = []
            selectedDrawingID = nil
            activeDrawingTool = nil
        }
        selectedSymbol = result.symbol
        chartGeneration = generation
        needsHistory = result.freshness == .cached
        lastChartCheck = Date()
        chartThrough = Date()
        livePriceTick = nil
        candles = result.candles
        dataFreshness = result.freshness
        lastErrorMessage = nil
        nextAnalysis = Date().addingTimeInterval(1)
        recomputeIndicators()
    }

    private var analysisTask: Task<Void,Never>?
    private var historyTask: Task<Void,Never>?
    var loadingHistory = false
    var tape: [TradePrint] = []

    func loadChart(symbol: MarketSymbol, timeframe: Timeframe,strictVenue:Bool = false) async {
        venueLocked = strictVenue
        let preference = ChartPreference(symbol,timeframe)
        preference.store()
        let timeframe = preference.timeframe
        if symbol.id != selectedSymbol.id || timeframe != self.timeframe { viewport.value = Viewport() }
        chartGeneration = nil
        chartThrough = Date()
        needsHistory = true
        lastChartCheck = Date()
        historyTask?.cancel()
        analysisTask?.cancel()
        loadingHistory = false
        let token = UUID()
        requestID = token
        selectedSymbol = symbol
        self.timeframe = timeframe
        isLoadingChart = true
        candles = []
        indicatorOutputs = []
        technicalSummary = nil
        findings = []
        dataFreshness = .unavailable
        lastErrorMessage = nil
        livePriceTick = nil
        tape = []
        activeDrawingTool = nil
        selectedDrawingID = nil
        recentSymbolIDs.removeAll { $0 == symbol.id }
        recentSymbolIDs.insert(symbol.id, at: 0)
        recentSymbolIDs = Array(recentSymbolIDs.prefix(12))
        await save(recentSymbolIDs, key: Keys.recents)
        do {
            let res = try await MarketDataManager.shared.fetchCandles(symbol: symbol, timeframe: timeframe,fallback:!strictVenue)
            guard token == requestID else { return }
            let revision = await TradeHub.shared.revision(res.symbol.provider)
            guard token == requestID else { return }
            install(res,generation:revision)
        } catch {
            guard token == requestID else { return }
            let revision = await TradeHub.shared.revision(symbol.provider)
            guard token == requestID else { return }
            chartGeneration = revision
            lastErrorMessage = error.localizedDescription
        }
        isLoadingChart = false
        if !symbol.streams, let quote = try? await MarketDataManager.shared.fetchQuote(symbol:symbol), token == requestID {
            quotes[symbol.id] = quote
        }
    }

    func toggleHistory() {
        if loadingHistory { historyTask?.cancel(); return }
        guard let first = candles.first else { return }
        let token = requestID
        loadingHistory = true
        historyTask = Task {
            defer { if token == requestID { loadingHistory = false } }
            do {
                let older = try await MarketDataManager.shared.older(selectedSymbol,timeframe,before:first.timestamp,count:candles.count)
                guard token == requestID, !Task.isCancelled else { return }
                candles = History.merge(older, Array(candles.dropFirst()))
                recomputeIndicators()
            } catch {
                if !Task.isCancelled { lastErrorMessage = error.localizedDescription }
            }
        }
    }

    func recomputeIndicators(tick:Bool = false) {
        if !tick { completedStudyBar = nil }
        let revise = tick && completedStudyBar != nil && completedStudyBar == candles.last?.timestamp
        let previous = revise ? indicatorOutputs:[]
        let patterns = findings
        analysisTask?.cancel()
        let series = candles, configs = activeIndicators.filter(\.isEnabled), id = selectedSymbol.id, tf = timeframe
        let includeSignals = showingSignals
        analysisTask = Task {
            let worker = Task.detached(priority: .userInitiated) {
                let outputs = configs.compactMap { config -> IndicatorOutput? in
                    guard !Task.isCancelled else { return nil }
                    if config.type == .rsi,let old = previous.first(where:{ $0.configID == config.id }),let updated = TechnicalIndicators.reviseRSI(config,rows:series,prior:old) { return updated }
                    if config.type == .ema,let old = previous.first(where:{ $0.configID == config.id }),let updated = TechnicalIndicators.reviseEMA(config,rows:series,prior:old) { return updated }
                    return TechnicalIndicators.compute(config: config, candles: series)
                }
                return (outputs, includeSignals ? TechnicalAnalysisEngine.analyze(symbolID: id, timeframe: tf, candles: series):nil, revise ? patterns:PatternEngine.detect(Array(series.dropLast().suffix(160))))
            }
            let result = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
            guard !Task.isCancelled else { return }
            completedStudyBar = series.last?.timestamp
            indicatorOutputs = result.0
            technicalSummary = result.1
            if !revise { findings = result.2 }
        }
    }

    private var lastStudyCheck: [String:Date] = [:]
    private var crossedBars: [UUID:Date] = [:]

    private func monitored(_ enabled: [PriceAlertRule]) -> Set<String> {
        var ids = Set(enabled.map(\.symbolID))
        ids.formUnion(paperEngine.positions.map(\.symbolID))
        ids.formUnion(paperEngine.openOrders.map(\.symbolID))
        ids.formUnion(paperEngine.spot.orders.map(\.symbolID))
        return ids
    }

    func refreshMonitored() async {
        let enabled = alertRules.filter(\.isEnabled)
        let ids = monitored(enabled)
        for id in ids {
            guard !Task.isCancelled else { return }
            guard let sym = SymbolCatalog.symbol(forID:id), sym.id == id, !sym.provider.requiresAPIKey else { continue }
            if id == selectedSymbol.id && livePriceTick.map({ abs($0.time.timeIntervalSinceNow) < 45 }) == true { continue }
            var bars: [Candle] = []
            if enabled.contains(where:{ $0.symbolID == id && $0.technical }),
               let result = try? await MarketDataManager.shared.fetchCandles(symbol:sym,timeframe:timeframe,fallback:false),
               result.freshness == .realTime { bars = result.candles }
            if let q = try? await MarketDataManager.shared.fetchQuote(symbol:sym), !Task.isCancelled {
                let previous = quotes[id]
                if let previous, previous.freshness == .realTime && previous.timestamp >= q.timestamp {
                    if !bars.isEmpty { evaluateAlertsAndPaperOrders(for:previous,additional:bars) }
                    continue
                }
                if previous == nil || q.freshness == .realTime { quotes[id] = q }
                evaluateAlertsAndPaperOrders(for:q,additional:bars)
            }
        }
    }

    func refreshWatchlistQuotes() async {
        guard watchlists.indices.contains(activeWatchlistIndex) else { return }
        let ids = watchlists[activeWatchlistIndex].symbolIDs
        for id in ids {
            guard let symbol = SymbolCatalog.symbol(forID: id), !symbol.streams else { continue }
            if let q = try? await MarketDataManager.shared.fetchQuote(symbol: symbol) {
                if let previous = quotes[id], previous.timestamp > q.timestamp { continue }
                quotes[id] = q
                evaluateAlertsAndPaperOrders(for: q)
            }
        }
    }

    func refreshNewsAndCalendar() async {
        if let news = try? await MarketDataManager.shared.fetchNews() {
            newsArticles = news
        }
        if let cal = try? await MarketDataManager.shared.fetchEconomicCalendar() {
            economicEvents = cal
        }
    }

    // MARK: - Alerts & Paper Execution

    private func evaluateAlertsAndPaperOrders(for quote: MarketQuote, additional: [Candle] = []) {
        guard quote.freshness == .realTime, abs(quote.timestamp.timeIntervalSinceNow) < 90 else { return }
        var didChangeAlerts = false
        let bars = quote.symbolID == selectedSymbol.id ? candles : additional
        let studyDue = !bars.isEmpty && (lastStudyCheck[quote.symbolID]?.timeIntervalSinceNow ?? -10) <= -1
        if studyDue { lastStudyCheck[quote.symbolID] = Date() }
        var outputs: [IndicatorType: [IndicatorSeriesPoint]] = [:]
        var metrics: [String: Double]?
        for i in alertRules.indices where alertRules[i].isEnabled && alertRules[i].symbolID == quote.symbolID {
            let rule = alertRules[i]
            if let last = rule.lastTriggeredAt, !rule.repeatAlert || Date().timeIntervalSince(last) < 60 { continue }
            let event: AlertTriggerEvent?
            if rule.technical {
                guard studyDue else { continue }
                var reason: String
                if rule.condition == .customExpression {
                    if metrics == nil {
                        metrics = MarketMetrics.values(Array(bars.suffix(500)))
                        metrics?["PRICE"] = quote.price
                        metrics?["CHANGE_PCT"] = quote.changePercent
                    }
                    guard let expr = rule.customCondition, MarketMetrics.matches(expr,metrics ?? [:]) else { continue }
                    reason = expr
                } else {
                    guard let type = rule.indicatorType, let stamp = bars.last?.timestamp, crossedBars[rule.id] != stamp else { continue }
                    if outputs[type] == nil {
                        outputs[type] = TechnicalIndicators.compute(config:IndicatorConfig(type:type),candles:Array(bars.suffix(500))).primary ?? []
                    }
                    guard AlertEngine.crosses(outputs[type] ?? [],threshold:rule.threshold,above:rule.condition == .indicatorCrossAbove) else { continue }
                    crossedBars[rule.id] = stamp
                    reason = "\(type.shortName) crossed \(rule.threshold)"
                }
                event = AlertTriggerEvent(ruleID:rule.id,symbolTicker:rule.symbolTicker,message:rule.notes.isEmpty ? reason : rule.notes,triggerPrice:quote.price)
            } else {
                event = AlertEngine.evaluate(rule:rule,quote:quote)
            }
            if let event {
                alertRules[i].lastTriggeredAt = Date()
                if !alertRules[i].repeatAlert {
                    alertRules[i].isEnabled = false
                }
                alertHistory.insert(event, at: 0)
                AlertEngine.postLocalNotification(for: event)
                didChangeAlerts = true
            }
        }
        if didChangeAlerts {
            Task {
                await save(alertRules, key: Keys.alerts)
                await save(alertHistory, key: Keys.alertHistory)
            }
        }

        guard quote.tradable() else { return }
        if paperEngine.spot.orders.contains(where:{ $0.symbolID == quote.symbolID }) {
            let before = paperEngine.spot.orders.count
            paperEngine.spot.observe(quote)
            if before != paperEngine.spot.orders.count { Task { await persistPaperState() } }
        }
        guard paperEngine.openOrders.contains(where:{ $0.symbolID == quote.symbolID }) ||
              paperEngine.positions.contains(where:{ $0.symbolID == quote.symbolID }) else { return }
        let ordersBefore = paperEngine.openOrders.count
        let closed = paperEngine.processPriceTick(symbolID: quote.symbolID, price: quote.price)
        if ordersBefore != paperEngine.openOrders.count || !closed.isEmpty {
            Task { await persistPaperState() }
        }
    }

    // MARK: - Persistence Helpers

    func persistTheme() { Task { await save(preferredScheme, key: Keys.theme) } }
    func persistWatchlists() { Task { await save(watchlists, key: Keys.watchlists) } }
    func persistDrawings() { Task { await save(drawings, key: Keys.drawings) } }
    func persistLayouts() { Task { await save(savedLayouts, key: Keys.layouts) } }
    func persistTemplates() { Task { await save(indicatorTemplates, key: Keys.templates) } }
    func persistAlerts() {
        Task {
            await save(alertRules, key: Keys.alerts)
            await save(alertHistory, key: Keys.alertHistory)
        }
    }
    func persistPaperState() async {
        await save(paperEngine,key:"paper_v2")
    }
    func persistJournal() { Task { await save(journalEntries, key: Keys.journal) } }

    func saveCurrentLayout(named name: String) {
        let pane = ChartPaneConfig(
            symbolID: selectedSymbol.id,
            timeframe: timeframe,
            chartType: chartType,
            indicators: activeIndicators
        )
        let layout = SavedChartLayout(
            name: name,
            layoutMode: layoutMode,
            isSynchronized: isSynchronized,
            panes: [pane] + (1..<layoutMode.paneCount).map { i in
                ChartPaneConfig(symbolID:paneSymbol(i).id,timeframe:timeframe,chartType:chartType,indicators:[])
            }
        )
        savedLayouts.insert(layout, at: 0)
        persistLayouts()
    }

    func saveIndicatorTemplate(named name: String) {
        let template = IndicatorTemplate(name: name, indicators: activeIndicators)
        indicatorTemplates.insert(template, at: 0)
        persistTemplates()
    }

    var resolvedColorScheme: ColorScheme? {
        switch preferredScheme {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }

    var visiblePriceBounds: (min: Double, max: Double) {
        guard let lo = candles.map(\.low).min(), let hi = candles.map(\.high).max(), hi > lo else {
            return (0, 100)
        }
        return (lo, hi)
    }

    func freshPrice(_ id: String) -> Double? {
        guard let q = quoteCells[id]?.value, q.tradable() else { return nil }
        return q.price
    }

    var livePriceDictionary: [String: Double] {
        Dictionary(uniqueKeysWithValues: quotes.map { ($0.key, $0.value.price) })
    }

    private func save<T: Encodable>(_ value: T, key: String) async {
        try? await LocalStore.shared.save(value, key: key)
    }
}
