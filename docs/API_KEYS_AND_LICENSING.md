# API Keys, Data Freshness & Licensing

## Required / Optional API Keys

You can enter keys directly inside the app under **Tools → Settings & API Keys** (stored securely in the iOS Keychain) **or** via `Config/Secrets.xcconfig` / GitHub Secrets.

| Provider | Asset Classes | API Key Required? | Data Freshness | Free Tier Notes |
|---|---|---|---|---|
| **Binance Public API** | Crypto & Altcoins (`*USDT`) | No | `LIVE` (REST + WebSocket) | May be geo-restricted in the US; app automatically falls back to Coinbase for major pairs |
| **Coinbase Exchange API** | Crypto (`BTC-USD`, `ETH-USD`, etc.) | No | `LIVE` (REST + WebSocket) | US-accessible public feed |
| **Twelve Data** | Stocks, ETFs, Indices, Forex, Commodities | Yes (`TWELVEDATA_API_KEY`) | `DELAYED` on free tier | Free personal tier available at twelvedata.com |
| **Finnhub** | Market News & Economic Calendar | Yes (`FINNHUB_API_KEY`) | Live/near-real-time | Free personal tier available at finnhub.io |
| **Polygon.io** | Optional future expansion | Yes (`POLYGON_API_KEY`) | Tier-dependent | Optional key slot pre-configured in Keychain & CI |

## Open-Source & Legal Compliance

- **Zero proprietary TradingView code**: ApexTrade does **not** include TradingView's proprietary Charting Library, paid data feeds, trademarks, or subscription bypasses.
- **Charting Engine**: `ApexTrade/Charting/ChartResources/chart.html` is a clean-room, self-contained HTML5 Canvas charting engine written specifically for this project (MIT-compatible, offline-capable, zero external CDN dependencies).
- **No Financial Advice / No Real-Money Execution**: All trading actions occur strictly inside `PaperTradingEngine` using virtual balances.
