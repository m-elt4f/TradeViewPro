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
    var selectedSymbol: MarketSymbol = SymbolCatalog.defaults[0]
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
    var technicalSummary: TechnicalAnalysisSummary?

    // Drawings
    var drawings: [DrawingObject] = []
    var activeDrawingTool: DrawingToolType?
    var selectedDrawingID: UUID?

    // Watchlists & Quotes
    var watchlists: [Watchlist] = [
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

        await loadChart(symbol: selectedSymbol, timeframe: timeframe)
    }

    // MARK: - Chart Loading & Live Streaming

    func loadChart(symbol: MarketSymbol, timeframe: Timeframe) async {
        self.selectedSymbol = symbol
        self.timeframe = timeframe
        self.isLoadingChart = true
        self.lastErrorMessage = nil

        // Track recents
        recentSymbolIDs.removeAll { $0 == symbol.id }
        recentSymbolIDs.insert(symbol.id, at: 0)
        recentSymbolIDs = Array(recentSymbolIDs.prefix(12))
        await save(recentSymbolIDs, key: Keys.recents)

        do {
            let res = try await MarketDataManager.shared.fetchCandles(symbol: symbol, timeframe: timeframe)
            self.candles = res.candles
            self.dataFreshness = res.freshness
            recomputeIndicators()
        } catch {
            self.lastErrorMessage = error.localizedDescription
            self.dataFreshness = .unavailable
            self.candles = []
            self.indicatorOutputs = []
            self.technicalSummary = nil
        }

        if let quote = try? await MarketDataManager.shared.fetchQuote(symbol: symbol) {
            quotes[symbol.id] = quote
            evaluateAlertsAndPaperOrders(for: quote)
        }

        isLoadingChart = false

        await MarketDataManager.shared.startLivePriceStream(for: symbol) { [weak self] price, date in
            Task { @MainActor [weak self] in
                guard let self, self.selectedSymbol.id == symbol.id else { return }
                self.livePriceTick = (price, date)
                if let last = self.candles.last {
                    self.candles[self.candles.count - 1] = Candle(
                        timestamp: last.timestamp,
                        open: last.open,
                        high: max(last.high, price),
                        low: min(last.low, price),
                        close: price,
                        volume: last.volume
                    )
                }
                let updatedQuote = MarketQuote(
                    symbolID: symbol.id,
                    price: price,
                    open: self.quotes[symbol.id]?.open ?? price,
                    high: max(self.quotes[symbol.id]?.high ?? price, price),
                    low: min(self.quotes[symbol.id]?.low ?? price, price),
                    previousClose: self.quotes[symbol.id]?.previousClose ?? price,
                    volume: self.quotes[symbol.id]?.volume ?? 0,
                    timestamp: date,
                    freshness: .realTime
                )
                self.quotes[symbol.id] = updatedQuote
                self.evaluateAlertsAndPaperOrders(for: updatedQuote)
            }
        }
    }

    func recomputeIndicators() {
        indicatorOutputs = activeIndicators
            .filter(\.isEnabled)
            .map { TechnicalIndicators.compute(config: $0, candles: candles) }
        technicalSummary = TechnicalAnalysisEngine.analyze(
            symbolID: selectedSymbol.id,
            timeframe: timeframe,
            candles: candles
        )
    }

    func refreshWatchlistQuotes() async {
        guard watchlists.indices.contains(activeWatchlistIndex) else { return }
        let ids = watchlists[activeWatchlistIndex].symbolIDs
        for id in ids {
            guard let symbol = SymbolCatalog.symbol(forID: id) else { continue }
            if let q = try? await MarketDataManager.shared.fetchQuote(symbol: symbol) {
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

    private func evaluateAlertsAndPaperOrders(for quote: MarketQuote) {
        var didChangeAlerts = false
        for i in alertRules.indices where alertRules[i].symbolID == quote.symbolID {
            if let event = AlertEngine.evaluate(
                rule: alertRules[i],
                quote: quote,
                candles: quote.symbolID == selectedSymbol.id ? candles : []
            ) {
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

        let closed = paperEngine.processPriceTick(symbolID: quote.symbolID, price: quote.price)
        if !closed.isEmpty {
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
        await save(paperEngine.account, key: Keys.paperAccount)
        await save(paperEngine.openOrders, key: Keys.paperOrders)
        await save(paperEngine.positions, key: Keys.paperPositions)
        await save(paperEngine.closedTrades, key: Keys.closedTrades)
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
            panes: [pane]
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

    var livePriceDictionary: [String: Double] {
        Dictionary(uniqueKeysWithValues: quotes.map { ($0.key, $0.value.price) })
    }

    private func save<T: Encodable>(_ value: T, key: String) async {
        try? await LocalStore.shared.save(value, key: key)
    }
}
