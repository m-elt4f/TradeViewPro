# Implementation report

## Crypto data

All listed crypto prices load automatically in the foreground. The overview and heatmap show 17 USD and nine USDT markets, each with its own token artwork. Open Symbols to search by name, ticker or exchange. The chart resolves to the venue shown in its header. See [provider coverage](API_KEYS_AND_LICENSING.md) for exact fallback behavior, pricing periods and limits.

## Charts

Native SwiftUI Canvas, standard glass controls on supported systems, light/dark themes, fullscreen, momentum scrolling, finger-anchored pinch zoom, axis stretch, long-press inspection, automatic bounds, log price and percentage labels. Layouts support 1, 2, 4, 9 and 16 panes. Secondary charts show candles on the selected interval. Sync shares bar count, offset and inspection time. Individual studies, drawings and alternate styles belong to the main single chart.

Candles, hollow candles, OHLC bars, line, area, baseline, volume-width candles, Heikin Ashi and close-derived Renko, range, Kagi and point-and-figure views are available. The latter views approximate price movement from sampled OHLC. They cannot recover intrabar paths. Spread uses same-currency closes with matching timestamps. Grouped intervals use an integer multiple of the selected fixed interval. Tick bars are a rolling sample. Replay scopes the chart only, hiding live indicators. Alerts, order fills and the strategy lab keep using the current source feed.

Twenty drawing modes in seven groups support persistent time and price anchors. Drag a tool over the chart to preview, or tap individual anchors. Select a drawing to edit, duplicate, lock, hide or delete it. Drag a handle to adjust one point. Use the quick bar to toggle OHLC snapping, undo or redo. Draw offers favorites, object management, color, width, line style, opacity, annotation text and one pen preset. There is no drawing count limit in the model. Large drawing libraries consume memory.

## Local analysis

36 indicator choices include a custom formula and DMI lines inside ADX. Multiple instances, parameter editing, visibility, colors and templates are supported. Anchored VWAP starts a specified number of bars back. Zig Zag can revise its latest segment. The formula engine accepts space-separated postfix expressions up to 48 tokens. For example `C RSI14 EMA5` smooths RSI, and `C EMA12 C EMA26 >` emits a long/cash signal. Calculations propagate missing warmup values. No code execution or proprietary script runtime is involved.

Signals combines a rule-based guide, closed-bar pattern heuristics and a summary of indicator readings. Heuristics include swings, support/resistance, breakouts, reversal shapes, triangles, flags, pennants, wedges, RSI divergence, three-candle gaps, order-block candidates and possible liquidity zones. Explanations describe each match. These are descriptive candidates and can be wrong. There is no generative model, MCP server or calibrated confidence score.

Scans support a finite catalog, live or cached history, saved comparison expressions, AND/OR, sorting and technical metrics. Alert creation accepts simple phrases such as “Alert me when price is above 50000”. Indicator rules compare successive values across a threshold. Technical alerts follow the active chart interval. A watchlist rule expands into individual crypto rules at creation. Rules have no expiry or fixed count cap. Repeating rules have a one-minute cooldown. Foreground trades from every subscribed market drive price checks. Technical rules outside the active chart use periodic history requests. iOS decides when [background refresh](https://developer.apple.com/documentation/backgroundtasks/choosing-background-strategies-for-your-app) runs. Continuous monitoring and guaranteed delivery are unavailable.

## Simulation, storage and limits

Paper trading covers long/short positions, orders, stop/target triggers, fees, market slippage, P&L, sizing and a journal. Limits fill entirely at their limit on an eligible observed price with enough cash. No queue position, funding, currency conversion, partial fills, liquidation or missing-tick reconstruction is modeled. USD and USDT use equal virtual units. The strategy lab tests long/cash allocation with last-bar exclusion, next-open fills, final liquidation, costs, mark-to-market drawdown, win rate, profit factor and an equity curve.

The private library merges watchlists, journal, templates, layouts, drawings, strategies, scans and rules by ID or text. Imported alerts start disabled. Paper state, trigger history, credentials, preferences and market caches stay local. Source bars also export as CSV or JSON.

No reliable unrestricted source was configured for options chains, bonds, yield curves, or market capitalization. No options analytics, bond screener, market-cap filter or broker orders are exposed. Optional equity, ETF, forex, index, commodity, calendar and news coverage depends on provider entitlements. The owner reported a successful Beta 1 installation on iPhone 17 Pro Max. No Beta 3 physical iPhone performance measurement, 120 Hz guarantee, long-running stream soak test or full 16-pane / 200-subscriber stress certification is claimed. See [PROGRESS.md](../PROGRESS.md) for actual CI evidence.
