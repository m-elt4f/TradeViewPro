# ApexTrade Architecture

```
ApexTrade/
├── App/              # @main entry, BGAppRefreshTask, @Observable AppEnvironment, TabView shell
├── Core/
│   ├── Theme/        # Apple Liquid Glass materials & adaptive dark/light tokens
│   ├── Storage/      # LocalStore (atomic JSON persistence + cache) & KeychainStore
│   ├── Networking/   # HTTPClient, WebSocketClient actor, APIConfiguration
│   └── Utilities/    # PriceFormatter & OSLog wrapper
├── Models/           # Pure Codable Sendable value types
├── Services/
│   ├── MarketData/   # Binance, Coinbase, Twelve Data, Finnhub + MarketDataManager
│   ├── Indicators/   # All 21 indicators + TechnicalAnalysisEngine summary scorer
│   ├── Alerts/       # AlertEngine (price, %, indicator, custom expression, UNNotifications)
│   └── PaperTrading/ # Pure simulated trading engine (market/limit, SL/TP, R:R, PnL)
├── Charting/         # WKWebView bridge, chart.html Canvas engine, transformations, 14-tool overlay
└── Views/            # Modular SwiftUI screens (Chart, Watchlist, Markets, Trade, Alerts, Tools, Settings)
```

## Key Technical Decisions

1. **Swift Concurrency & `@Observable`**: Network calls run off the main actor via `HTTPClient`, `WebSocketClient`, and `MarketDataManager` actors; UI updates publish on `@MainActor`.
2. **Data Integrity First**: Zero mock or random prices are generated when offline or missing keys. Every quote displays an explicit `LIVE`, `DELAYED`, or `CACHED` badge.
3. **iOS Background Constraints**: Real-time WebSocket evaluation runs while active; background checks use `BGAppRefreshTask` (`com.apextrade.personal.alertRefresh`) scheduled every 15 minutes (actual cadence managed by iOS).
