# ApexTrade — Personal Professional iOS Trading Platform

ApexTrade is a native Swift/SwiftUI iOS trading and market analysis application built for personal use with Apple Liquid Glass aesthetics, zero ads, zero subscriptions, zero telemetry, and zero backend dependency.

## Environment & Signing Transparency

- This repository was generated in a Linux environment without `xcodebuild` or Apple signing credentials. It **must** be compiled and archived on macOS (either locally in Xcode 16+ or automatically via the included `.github/workflows/ios-build-and-release.yml` on `macos-15`).
- No pre-built `.ipa` is included because an iOS `.ipa` is only installable on an iPhone once signed with your Apple Developer certificate and provisioning profile.

## Key Features Implemented

- **Liquid Glass Native UI**: Frosted translucent cards (`.ultraThinMaterial`), adaptive dark and light modes, rounded geometry, native SwiftUI sheets/menus/navigation.
- **Interactive Charting Engine** (`ChartResources/chart.html` + `ChartWebView.swift`): High-DPI offline-capable HTML5 Canvas engine (zero external CDNs, zero proprietary TradingView code). Supports Candlestick, Hollow Candles, Heikin Ashi, Bars, Line, Area, Baseline, and Renko across 13 timeframes (`1s` through `1M`), pinch-to-zoom, pan, crosshair HUD, multi-chart layouts (`1`, `2 Vertical`, `2 Horizontal`, `4 Grid`), synchronized layouts, and fullscreen mode.
- **All 21 Technical Indicators** (`TechnicalIndicators.swift`): SMA, EMA, WMA, VWMA, RSI, MACD, Bollinger Bands, Stochastic, Stochastic RSI, ATR, ADX, CCI, OBV, MFI, Ichimoku Cloud, VWAP, Parabolic SAR, Supertrend, Fibonacci Levels, Pivot Points, and Volume Profile — plus customizable parameters, saved templates, and a composite Buy/Neutral/Sell summary engine (`TechnicalAnalysisEngine.swift`).
- **14 Drawing Tools** (`NativeDrawingOverlay.swift`): Trend line, horizontal line, vertical line, ray, parallel channel, Fib retracement, Fib extension, rectangle, S/R zone, long/short position tools, text annotation, arrow, and price range measurement — with anchor dragging, locking, deletion, and persistence.
- **Real Market Data (Zero Fabricated Prices)**:
  - **Binance & Coinbase**: Public REST + WebSocket real-time crypto (`LIVE`, zero API key required, automatic Coinbase fallback for US-restricted Binance pairs).
  - **Twelve Data**: Stocks, ETFs, Forex, Indices, Commodities (free personal API key; explicitly tagged `DELAYED`).
  - **Finnhub**: Market news and economic calendar (free personal API key).
- **Watchlists, Alerts, Paper Trading & Tools**: Multiple watchlists with drag reordering and recents, local price/percentage/indicator/custom alerts with `BGAppRefreshTask`, full simulated paper trading (`$100,000` virtual balance, market/limit orders, SL/TP, R:R, PnL, trade history), heatmap, screener, trading journal, and risk/position-size calculator.

## Quick Start

1. Push this repository to a **private** GitHub repository (see `docs/INSTALLATION.md`).
2. To build locally on macOS:
   ```bash
   brew install xcodegen
   xcodegen generate --spec project.yml
   open ApexTrade.xcodeproj
   ```
3. To build automatically on GitHub Actions, push to `main` or tag `v1.0.0`.
