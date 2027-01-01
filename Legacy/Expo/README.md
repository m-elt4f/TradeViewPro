# TradeView Pro

An independent, dark-mode iOS trading, charting, technical analysis, and options analytics application built with **React Native (Expo)**, **TypeScript**, **Lightweight Charts** (Apache 2.0, with in-chart attribution), **Zustand**, and **Supabase**.

## Features Implemented

- **15 iOS Screens**: Home / Market Overview, Advanced Chart, Watchlist, Market Screener, Stock Details, Crypto Details, Forex Details, Options Analytics, Alerts, Indicator Library, Drawing Tools, Chart Layout Manager, User Profile, Settings, and Subscription / Data Provider Settings.
- **Charting Engine**: Candlestick, Bar, Line, Area, Heikin Ashi, Renko, Kagi, Point & Figure, Line Break, Range Bars, Volume Candles, Tick aggregation, 1–16 synchronized chart layouts, crosshair, price/time scales, Bar Replay, and Lightweight Charts WebView bridge.
- **52 Technical Indicators**: SMA, EMA, WMA, DEMA, TEMA, HMA, RMA, SMMA, VWMA, LSMA, KAMA, Ichimoku Cloud, Parabolic SAR, Supertrend, ADX, Aroon, RSI, MACD, Stochastic, Stochastic RSI, CCI, ROC, Momentum, Williams %R, TRIX, AO, AC, Ultimate Oscillator, CMO, TSI, PPO, DPO, Balance of Power, Fisher Transform, Bollinger Bands, BB Width, BB %B, ATR, NATR, Donchian Channels, Keltner Channels, Historical Volatility, Choppiness Index, VWAP, OBV, MFI, CMF, A/D Line, EOM, Elder Force Index, Pivot Points Standard, and Volume Profile (POC/VAH/VAL) — plus **indicator-on-indicator pipelines** and saved templates.
- **Volume Analysis**: Fixed Range, Visible Range, and Session Volume Profile with Point of Control (POC), Value Area High/Low (VAH/VAL), and Volume Footprint/Delta **strictly only when source data includes true taker buy/sell volume** (never fabricated).
- **Options Analytics**: Black-Scholes pricing & Greeks (Delta, Gamma, Theta, Vega, Rho), Implied Volatility Newton-Raphson solver, Expected Move, Max Pain, Put/Call ratio (volume & OI), and Options Volume Profile. Never displays fabricated options chains.
- **Pattern Detection**: Doji, Hammer, Shooting Star, Bullish/Bearish Engulfing, Morning/Evening Star, Double Top/Bottom, and Ascending/Descending Triangles.
- **Drawing Tools**: 15 tools (trendline, horizontal/vertical lines, ray, channel, parallel channel, Fib retracement/extension, rectangle, text, price label, support/resistance, risk/reward, long/short position) with sync and persistence.
- **Multi-Condition Alerts**: Price crossing/above/below, % change, RSI, MACD crossover, EMA crossover, AND/OR multi-condition logic, non-expiring option, push notifications, and history.
- **Market Data Adapters**: Coinbase public crypto REST + WebSocket (no API key required), plus configurable secure-proxy adapters for US Stocks, Forex, and Options. Exponential backoff reconnection and TTL caching.
- **Supabase Backend Schema**: SQL migration (`supabase/migrations/20260101000000_initial_schema.sql`) with Row Level Security (RLS) policies for profiles, watchlists, chart layouts, indicator templates, drawings, alerts, and alert events. App runs cleanly in local/demo mode without Supabase keys.

## Quick Start

```bash
cp .env.example .env
npm install
npm test
npm run typecheck
npm run ios
```

## Documentation

- [API Configuration & Data Providers](docs/API_CONFIGURATION.md)
- [iOS IPA Build & Installation Guide](docs/IOS_IPA_INSTALLATION.md)
- [Known Limitations & Verification Status](docs/KNOWN_LIMITATIONS.md)

## License & Attribution

Application source is licensed under MIT. Chart rendering uses **TradingView Lightweight Charts** under Apache 2.0 with attribution rendered inside the chart view. No proprietary TradingView source code, logos, or paid assets are included.
