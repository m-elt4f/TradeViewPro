import SwiftUI
import Observation

/// Central @Observable application store wired into SwiftUI environment.
/// Manages watchlists, chart layouts, indicators, drawings, alerts, paper trading, journal, and theme state.
@MainActor
@Observable
final class AppEnvironment {
    // Appearance
    var preferredScheme: String = "dark" // system | dark | light

    // Active Chart State
    var selectedSymbol: MarketSymbol = SymbolCatalog.defaults[9]
    var timeframe: Timeframe = .h1
    var chartType: ChartType = .candlestick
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
    var activeIndicators: [IndicatorConfig] = [
        IndicatorConfig(type: .ema),
        IndicatorConfig(type: .rsi)
    ]
    var indicatorOutputs: [IndicatorOutput] = []
    var indicatorTemplates: [IndicatorTemplate] = []
    var findings: [Finding] = []
    var technicalSummary: TechnicalAnalysisSummary?

    // Drawings
    var drawings: [DrawingObject] = []
    var activeDrawingTool: DrawingToolType?
    var selectedDrawingID: UUID?

    var penColor = "#38BDF8"
    var penWidth = 1.8
    var penText = "Note"
    var undoStack: [[DrawingObject]] = []
    var redoStack: [[DrawingObject]] = []
    var paneIDs: [Int:String] = [:]

    func recordDrawingChange(_ old: [DrawingObject]) {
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
        Watchlist(name:"Favorites",symbolIDs:[SymbolCatalog.defaults[9].id,SymbolCatalog.defaults[10].id]),
        Watchlist(name: "Core Markets", symbolIDs: [
            SymbolCatalog.defaults[0].id,
            SymbolCatalog.defaults[1].id,
            SymbolCatalog.defaults[2].id,
            SymbolCatalog.defaults[11].id,
            SymbolCatalog.defaults[12].id,
            SymbolCatalog.defaults[17].id,
            SymbolCatalog.defaults[23].id
        ]),
        Watchlist(name: "Crypto Majors", symbolIDs: SymbolCatalog.defaults.filter { $0.assetClass == .crypto || $0.assetClass == .altcoin }.map(\.id))
    ]
    var activeWatchlistIndex: Int = 0
    var recentSymbolIDs: [String] = []
    var quotes: [String: MarketQuote] = [:]

    // Alerts
    var alertRules: [PriceAlertRule] = []
    var alertHistory: [AlertTriggerEvent] = []

    // Paper Trading
    var paperEngine = PaperTradingEngine(account: PaperAccount())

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

    init() {
        Task { await bootstrap() }
    }

    func bootstrap() async {
        if let saved: String = await LocalStore.shared.load(String.self, key: Keys.theme) {
            preferredScheme = saved
        }
        if let wl: [Watchlist] = await LocalStore.shared.load([Watchlist].self, key: Keys.watchlists), !wl.isEmpty {
            watchlists = wl
        }
        if let rec: [String] = await LocalStore.shared.load([String].self, key: Keys.recents) {
            recentSymbolIDs = rec
        }
        if let lay: [SavedChartLayout] = await LocalStore.shared.load([SavedChartLayout].self, key: Keys.layouts) {
            savedLayouts = lay
        }
        if let tmpl: [IndicatorTemplate] = await LocalStore.shared.load([IndicatorTemplate].self, key: Keys.templates) {
            indicatorTemplates = tmpl
        }
        if let drw: [DrawingObject] = await LocalStore.shared.load([DrawingObject].self, key: Keys.drawings) {
            drawings = drw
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
        await loadChart(symbol: selectedSymbol, timeframe: timeframe)
    }

    // MARK: - Chart Loading & Live Streaming

    private var requestID = UUID()
    private var streamTask: Task<Void,Never>?
    private var analysisTask: Task<Void,Never>?
    private var historyTask: Task<Void,Never>?
    var loadingHistory = false
    var tape: [TradePrint] = []

    func loadChart(symbol: MarketSymbol, timeframe: Timeframe) async {
        streamTask?.cancel()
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
            let res = try await MarketDataManager.shared.fetchCandles(symbol: symbol, timeframe: timeframe)
            guard token == requestID else { return }
            candles = res.candles
            dataFreshness = res.freshness
            recomputeIndicators()
        } catch {
            guard token == requestID else { return }
            lastErrorMessage = error.localizedDescription
        }
        isLoadingChart = false
        if !candles.isEmpty && !symbol.provider.requiresAPIKey {
            streamTask = Task { [weak self] in
                let events = await TradeHub.shared.subscribe(symbol)
                var nextAnalysis = Date()
                for await trade in events {
                    guard let self, token == self.requestID, !Task.isCancelled else { break }
                    guard trade.time >= (self.livePriceTick?.time ?? .distantPast) else { continue }
                    self.livePriceTick = (trade.price, trade.time)
                    self.tape.append(trade)
                    if self.tape.count > 2000 { self.tape.removeFirst(500) }
                    History.apply(trade, to: &self.candles, timeframe: timeframe)
                    self.dataFreshness = .realTime
                    let old = self.quotes[symbol.id]
                    let quote = MarketQuote(symbolID: symbol.id, price: trade.price, open: old?.open ?? trade.price,
                        high: max(old?.high ?? trade.price,trade.price), low: min(old?.low ?? trade.price,trade.price),
                        previousClose: old?.previousClose ?? trade.price, volume: (old?.volume ?? 0) + trade.size,
                        timestamp: trade.time, freshness: .realTime)
                    self.quotes[symbol.id] = quote
                    self.evaluateAlertsAndPaperOrders(for: quote)
                    if Date() >= nextAnalysis {
                        self.recomputeIndicators()
                        nextAnalysis = Date().addingTimeInterval(self.candles.count > 5000 ? 5 : 1)
                    }
                }
            }
        }
        if let quote = try? await MarketDataManager.shared.fetchQuote(symbol: symbol), token == requestID {
            let tick = livePriceTick
            let newer = (tick?.time ?? .distantPast) > quote.timestamp
            let current = MarketQuote(symbolID: symbol.id, price: newer ? tick!.price : quote.price,
                open: quote.open, high: quote.high, low: quote.low, previousClose: quote.previousClose,
                volume: quote.volume, timestamp: newer ? tick!.time : quote.timestamp,
                freshness: newer ? .realTime : quote.freshness)
            quotes[symbol.id] = current
            if !newer { evaluateAlertsAndPaperOrders(for: current) }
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

    func recomputeIndicators() {
        analysisTask?.cancel()
        let series = candles, configs = activeIndicators.filter(\.isEnabled), id = selectedSymbol.id, tf = timeframe
        analysisTask = Task {
            let worker = Task.detached(priority: .userInitiated) {
                let outputs = configs.compactMap { config -> IndicatorOutput? in
                    guard !Task.isCancelled else { return nil }
                    return TechnicalIndicators.compute(config: config, candles: series)
                }
                return (outputs, TechnicalAnalysisEngine.analyze(symbolID: id, timeframe: tf, candles: series), PatternEngine.detect(Array(series.dropLast().suffix(160))))
            }
            let result = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
            guard !Task.isCancelled else { return }
            indicatorOutputs = result.0
            technicalSummary = result.1
            findings = result.2
        }
    }

    private var lastStudyCheck: [String:Date] = [:]
    private var crossedBars: [UUID:Date] = [:]

    func refreshMonitored() async {
        let enabled = alertRules.filter(\.isEnabled)
        let ids = Set(enabled.map(\.symbolID) + paperEngine.positions.map(\.symbolID) + paperEngine.openOrders.map(\.symbolID))
        for id in ids {
            guard !Task.isCancelled else { return }
            guard let sym = SymbolCatalog.symbol(forID:id), !sym.provider.requiresAPIKey else { continue }
            if id == selectedSymbol.id && livePriceTick.map({ abs($0.time.timeIntervalSinceNow) < 45 }) == true { continue }
            var bars: [Candle] = []
            if enabled.contains(where:{ $0.symbolID == id && $0.technical }),
               let result = try? await MarketDataManager.shared.fetchCandles(symbol:sym,timeframe:timeframe),
               result.freshness == .realTime { bars = result.candles }
            if let q = try? await MarketDataManager.shared.fetchQuote(symbol:sym), !Task.isCancelled {
                if let previous = quotes[id], previous.timestamp > q.timestamp { continue }
                quotes[id] = q
                evaluateAlertsAndPaperOrders(for:q,additional:bars)
            }
        }
    }

    func refreshWatchlistQuotes() async {
        guard watchlists.indices.contains(activeWatchlistIndex) else { return }
        let ids = watchlists[activeWatchlistIndex].symbolIDs
        for id in ids {
            guard let symbol = SymbolCatalog.symbol(forID: id) else { continue }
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
        guard let q = quotes[id], q.freshness == .realTime, abs(q.timestamp.timeIntervalSinceNow) < 90 else { return nil }
        return q.price
    }

    var livePriceDictionary: [String: Double] {
        Dictionary(uniqueKeysWithValues: quotes.map { ($0.key, $0.value.price) })
    }

    private func save<T: Encodable>(_ value: T, key: String) async {
        try? await LocalStore.shared.save(value, key: key)
    }
}
