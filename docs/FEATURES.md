# Implementation report

## Beta 6

The first welcome waits for Continue even with Reduce Motion. Completion migrates from Beta 4 or 5. Session checks hide protected views while preserving the live app environment. Network failures offer retry. Invalid, expired or revoked sessions require activation. See [access and privacy](ACCESS.md).

The compact chart strip groups market, interval, status, news, drawing, indicators and More. Editing reuses the strip. Changing interval or market saves the selection before loading. Beta 5 did not persist the active interval, so the first upgrade can still start at 1h. Subsequent selections persist independently of feed reconnection.

Trade World AI floats across the entire chart screen including panes. Drag freely or use VoiceOver position actions. The normalized position survives rotation and relaunch. The chat retains up to 40 messages including local image previews in memory across panel dismissal. Clear it with the trash button. A cold launch clears the transcript. Follow up with “15m” for the last analyzed instrument or “دوباره” to repeat. Five idle seconds start a fade to 30 percent. The panel defaults to Dari. Try “Analyze Bitcoin”, “BTC-USD 1h” or “بیت کوین را تحلیل کن”. Calculations use source OHLCV, not synthetic chart transforms. The panel analyzes the primary symbol in a grid. At least 55 closed bars are required. It shows venue, interval, bar start, data status, gaps, EMA, RSI, MACD, selected indicator samples where aligned, volume relative to the prior 20 bars and conditional range scenarios. Old data, including old replay selections and some closed sessions, can suppress the report. No trading actions.

Photos are read locally with Apple Vision, downsampled to 2100 pixels. The app looks for supported tickers, exact timeframe tokens and possible decimal labels at the right edge. It cannot infer full candles, authenticate a screenshot or reliably detect every venue. Compare the reported venue with the original. Market requests use existing providers and can fall back to an alternate venue with the same quote currency. No image or prompt goes to a hosted AI model. Automated tests exercise label parsing, not end-to-end Photos capture or OCR accuracy.

Measurement boxes follow selection. Tap away to hide, tap the saved drawing to restore. Quote rows observe their own symbols. Paper equity observes position marks. The stream batches updates and the UI caches credential availability. See [measurement results](../PROGRESS.md) for what was actually profiled.

## Crypto data

All listed crypto prices load automatically in the foreground. The overview and heatmap show 17 USD and nine USDT markets, each with its own token artwork. Open Symbols to search by name, ticker or exchange. The chart resolves to the venue shown in its header. See [provider coverage](API_KEYS_AND_LICENSING.md) for exact fallback behavior, pricing periods and limits.

## Charts

Native SwiftUI Canvas, standard glass controls on supported systems, light/dark themes, fullscreen, momentum scrolling, finger-anchored pinch zoom, axis stretch, long-press inspection, automatic bounds, log price and percentage labels. Layouts support 1, 2, 4, 9 and 16 panes. Secondary charts show candles on the selected interval. Sync shares bar count, offset and inspection time. Individual studies, drawings and alternate styles belong to the main single chart.

Candles, hollow candles, OHLC bars, line, area, baseline, volume-width candles, Heikin Ashi and close-derived Renko, range, Kagi and point-and-figure views are available. The latter views approximate price movement from sampled OHLC. They cannot recover intrabar paths. Spread uses same-currency closes with matching timestamps. Grouped intervals use an integer multiple of the selected fixed interval. Tick bars are a rolling sample. Replay scopes the chart only, hiding live indicators. Alerts, order fills and the strategy lab keep using the current source feed.

Twenty-nine drawing modes in six groups support persistent time and price anchors. Drag a tool over the chart to preview, or tap individual anchors. Select a drawing to edit, duplicate, lock, hide or delete it. Drag a handle to adjust one point. Use the quick bar to toggle OHLC snapping, undo or redo. Draw offers favorites, object management, color, width, line style, opacity, annotation text and one pen preset. There is no drawing count limit in the model. Large drawing libraries consume memory.

### Forecasting and Measurement

- Long Position and Short Position take entry, stop and target, then display signed price changes and the reward/risk ratio. These are drawings only.
- Position Forecast marks a manually chosen destination and elapsed time. Add scenario space reserves room to the right. Future coordinates extrapolate the last loaded bar spacing and cannot predict trading gaps.
- Bars Pattern copies the close path between two source anchors. Ghost Feed copies translucent candles. Set the third anchor to translate the original first open onto the desired starting level. Both are manual scenarios.
- Sector takes a center, radius and end direction. Price Range, Date Range and Date and Price Range use two points.
- Anchored VWAP uses volume-weighted typical prices from one anchor through the displayed history. Fixed Range Volume Profile uses two endpoints. Anchored Volume Profile runs from an anchor to the latest loaded bar. Each profile assigns volume to 24 bins by bar typical price. This approximates volume at price. It cannot recover exchange transactions. Use ordinary candles for volume and pattern tools. Missing ranges or volume are flagged.

Tap the purple bolt for headline mentions of the chart symbol. Broader context is explicitly separated. The clock opens the session timeline. Markets provides feed and calendar filters. See [coverage and privacy](API_KEYS_AND_LICENSING.md). The welcome screen uses the supplied square JPEG, a separate Earth plate, 12 source candle cutouts and the original wordmark. The 1024 opaque AppIcon is compiled into device sizes by Xcode. Replay the animation in Settings. Reduce Motion uses a static Continue screen.

## Local analysis

36 indicator choices include a custom formula and DMI lines inside ADX. Multiple instances, parameter editing, visibility, colors and templates are supported. Anchored VWAP starts a specified number of bars back. Zig Zag can revise its latest segment. The formula engine accepts space-separated postfix expressions up to 48 tokens. For example `C RSI14 EMA5` smooths RSI, and `C EMA12 C EMA26 >` emits a long/cash signal. Calculations propagate missing warmup values. No code execution or proprietary script runtime is involved.

Signals combines a rule-based guide, closed-bar pattern heuristics and a summary of indicator readings. Heuristics include swings, support/resistance, breakouts, reversal shapes, triangles, flags, pennants, wedges, RSI divergence, three-candle gaps, order-block candidates and possible liquidity zones. Explanations describe each match. These are descriptive candidates and can be wrong. There is no generative model, MCP server or calibrated confidence score.

Scans support a finite catalog, live or cached history, saved comparison expressions, AND/OR, sorting and technical metrics. Alert creation accepts simple phrases such as “Alert me when price is above 50000”. Indicator rules compare successive values across a threshold. Technical alerts follow the active chart interval. A watchlist rule expands into individual crypto rules at creation. Rules have no expiry or fixed count cap. Repeating rules have a one-minute cooldown. Foreground trades from every subscribed market drive price checks. Technical rules outside the active chart use periodic history requests. iOS decides when [background refresh](https://developer.apple.com/documentation/backgroundtasks/choosing-background-strategies-for-your-app) runs. Continuous monitoring and guaranteed delivery are unavailable.

## Simulation, storage and limits

Paper trading covers long/short positions, orders, stop/target triggers, fees, market slippage, P&L, sizing and a journal. Limits fill entirely at their limit on an eligible observed price with enough cash. No queue position, funding, currency conversion, partial fills, liquidation or missing-tick reconstruction is modeled. USD and USDT use equal virtual units. The strategy lab tests long/cash allocation with last-bar exclusion, next-open fills, final liquidation, costs, mark-to-market drawdown, win rate, profit factor and an equity curve.

The private library merges watchlists, journal, templates, layouts, drawings, strategies, scans and rules by ID or text. Imported alerts start disabled. Paper state, trigger history, credentials, preferences and market caches stay local. Source bars also export as CSV or JSON.

No reliable unrestricted source was configured for options chains, bonds, yield curves, or market capitalization. No options analytics, bond screener, market-cap filter or broker orders are exposed. Optional equity, ETF, forex, index, commodity and supplemental Finnhub coverage depends on provider entitlements. The owner reported a successful Beta 1 installation on iPhone 17 Pro Max. No Beta 4 physical iPhone performance measurement, 120 Hz guarantee, long-running stream soak test or full 16-pane / 200-subscriber stress certification is claimed. See [PROGRESS.md](../PROGRESS.md) for actual CI evidence.
