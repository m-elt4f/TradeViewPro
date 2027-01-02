# Implementation report

## Beta 11

The shared Desk styles use inline navigation titles, Dynamic Type text roles, 48-point minimum list rows and 44-point control targets. Lists can grow for wrapped text. Comparable filters and information sheets share modifiers. Native menus keep system sizing. See [Drawings, Indicators, More, ratio, risk, Settings, Status and Controls](beta11/Menus.png). Reviewed primary tabs, tickets, analysis, English and Dari chat, news, calendar, access and welcome. Some simulator feeds were unavailable or stale. The earlier run also showed populated markets. Coverage includes representative layouts, not every language, orientation and text size combination.

### One-tap ranges

Date and Price Range, Price Range and Date Range default to the same bar’s low and high on eligible source charts. The new preference ignores the old Body default because an explicit legacy Body choice is indistinguishable. Reselect Body in Drawings → Style if preferred. Existing snapshots and manual drawings remain intact. The first and last edges use the rendered width. Duration uses the source interval. Tests include adjacent bars, panning, zoom, log scale, rotation, serialization and 5m through 4h.

![Production Canvas rendered in the simulator with controlled five-minute bullish, bearish and doji test bars, dark and light](beta11/Wicks.png)

### Position drawings

Beta 8 reserved horizontal space. Beta 10 allowed nearly zero width and multiplied already translucent fills by style opacity. Beta 11 reserves up to 84 points as a minimum display span, limited by plot width, with matching hit geometry. The stored time and price anchors remain unchanged. New placements accept either order of two levels straddling entry. Invalid saved levels remain editable with a warning. A separate underlay keeps fills behind candles. The foreground draws borders, one entry line and price badges. Select to see details and handles. The ratio lock and demo sizing use the original price calculations.

**Beta 10 selected Long and Short**

![Earlier simulator capture](beta11/Before.png)

**Beta 11 selected and deselected Long, then selected and deselected Short**

![BTC-USD on the simulator with existing personal chart overlays from earlier UI tests](beta11/Positions.png)

![Dark and light landscape](beta11/Wide.png)

These are independent simulator captures. Market prices and other drawings differ between runs. [85 tests passed](https://github.com/m-elt4f/TradeViewPro/actions/runs/53340439434). [Performance and verification](../PROGRESS.md#beta-11).

## Beta 10

### Measuring one candle

In Drawings → Style, enable One-tap candle range and choose Body (the default) or Full Candle (includes both wicks). Tap the price bar with Date and Price Range, Price Range or Date Range. The two prices come from the same bar. For a doji the body has zero height. Use Full Candle to see the wick span. Drag instead of tapping to draw freely. The shortcut stays off on grouped, tick, synthetic, sampled and daily reference charts.

The measurement stores the source opening time, the true interval end and a snapshot of the prices when tapped. On that interval the chart projects both handles onto the rendered candle edges. The price snapshot stays fixed if the live candle changes. Other intervals display the stored time span. Moving or adjusting a snapped range converts it to manual geometry. Pre-existing manual and Beta 9 ranges retain their original anchors because older data cannot reliably distinguish a manual measurement from an automatic one.

### Positions

Place entry, stop and target in that order. Drag the stop or target horizontally to change the shared width. The green and red zones share one entry line. Select a position for handles and details. Crowded axis badges give the selection priority. Off-screen levels remain accessible through the % risk panel.

R:R uses risk first, reward second. Choose Keep stop or Keep target, tap a preset or enter both positive numbers, review the resulting prices and tap Apply. The opposite level is rounded to the chart's decimal price increment. This is a chart estimate based on symbol precision. An exchange may enforce different order increments. Entry and the fixed leg stay unchanged. Tick rounding can make the effective ratio differ from the request. When locked, dragging either leg adjusts the other. Dragging entry uses the chosen fixed leg. Invalid changes are rejected. Whole-position moves remain available. All changes are local drawing edits. No orders are placed.

### Chart chat and navigation

Baymax explains closed candles using the last close, two 20-bar ranges, exponential averages, RSI, MACD and available volume. It distinguishes a wick crossing from a close beyond a level. Try “Where is support?”, “What about volume?”, “What invalidates this?”, “چرا؟”, “مقاومت کجاست؟” or “حجم معاملات”. Follow-ups reuse the last requested symbol, venue and interval with a refreshed data snapshot. The current-chart shortcut returns to the visible market. Local rules support a bounded set of requests. No remote AI service is used. Press a message for copying. Long-press the chart symbol for Jump to latest candle, which retains zoom.

### Rendering and verification

A single viewport snapshot can be reused while moving a crosshair or drawing. A change in the candle buffer, extent, oscillator split, viewport, scale or pinned levels invalidates it. Same-bar RSI and EMA revisions use closed-bar state. The full-series implementation remains the reference and handles changes of history, settings and candle. The repeatable dense benchmark measures coordinate conversion, label collision checks and four EMA line projections over 20 viewport positions. It excludes GPU work and text rasterization.


[Final simulator run](https://github.com/m-elt4f/TradeViewPro/actions/runs/53306513741) passed 70 core/integration and 13 UI tests. Dense calculations, viewport math and full EMA averaged 24, 2 and 9 ms respectively, compared with 61, 5 and 16 ms on the [same workload with Beta 9](https://github.com/m-elt4f/TradeViewPro/actions/runs/53300240331). Callback sampling still recorded gaps during automation. See [the complete comparison](../PROGRESS.md#beta-10) for run variation and device limitations.

## Beta 9

- Tap the waveform beside the quote for Smart analysis. It reports a snapshot of up to 300 closed source candles, EMA 20/50 direction, successive 20-bar ranges, RSI, MACD, volume and conditional break levels. The last close confirms a break of the previous 20 highs or lows. A wick returning inside is only a possible rejection. Current and Compare use source candles even on transformed charts. Tap a level to show a temporary orange line. The clear button restores ordinary scaling. The Chart labels disclosure lists patterns, study levels and personal drawings.
- Compare defaults to 15m, 1h and 4h. Use the interval menus to change them. Requests are exchange-specific, share in-flight work and expire after 45 seconds or a candle boundary on the next request. Gapped histories are excluded from consensus. This can exclude exchange sessions with overnight breaks. Missing data stays unavailable. Open a referenced chart to switch intervals.
- Baymax uses the same closed-bar assessment in English and Dari. Try “why”, “support”, “volume”, “bullish”, “چرا”, “مقاومت” or “حجم” after an analysis. Follow-ups request the prior instrument and interval. Results may change after new closes. There is no remote language model.
- Tap the body or wick with Price Range, Date Range or Date and Price Range to use its source low, high and interval. Drag for manual placement or disable One-tap candle range in Drawings → Style. Tick, grouped, synthetic, sampled and daily-reference views do not apply this shortcut. Selection reveals measurement details. The floating label pass reserves the crosshair readout, ranks selected and analysis labels first, then places lower priority text in free space. Some labels are omitted at high density. Zoom or select the object for detail.
- Long and Short use entry, stop and target anchors in that order. Invalid orientation is marked. Select a position and tap % for example sizing. Gross reward divided by gross risk is separate from estimated net outcomes. The risk budget uses free demo cash, including stop-side fees in the size calculation. Size is capped by cash or leveraged margin. Funding, slippage, actual liquidation costs, gaps, non-unit contracts and currency conversion are outside this estimate.
- More → Replay practice opens a separate historical session on a frozen sample. Move the slider before ordering. Each step reveals one completed candle. Indicators and analysis consume only the revealed prefix. The independent 10,000-unit ledger accepts one fully collateralized long or short at a time. A queued order fills at the next observed open unless the opening gap invalidates its bracket or available cash. Manual closes fill at next open. Stops fill at the stop or worse open and targets at their stated price. If both levels are touched after opening inside the bracket, the stop wins. Fees are 10 bp per side. The last candle closes remaining exposure. No order book, spreads, partial fills, borrowing, currency conversion or funding are modeled. The sample can contain gaps. Resetting or leaving discards the practice book. Existing live demo and alert services continue independently.
- Same-candle EMA refreshes reuse the previous closed value. Config changes, history reloads and candle rollover trigger full calculations. Signals computes its full composite when its panel is open. Other studies keep the existing off-main calculation path. The chart loupe skips candle geometry outside its lens.

## Beta 8

The study editor and custom script preview use independent minus and plus buttons around each value. Controls move below the parameter name when space is tight. The account summary, activity counts and empty states share one design in both paper modes. Scroll the account header with its activity list in landscape. Confirm each new paper order after reviewing its side, quantity and price or market type. Quotes can change before submission. Existing simulator fill rules apply at submission.

Chart chat has a black canvas, a glass header with the current market, a language switch and a separate composer. The white robot blinks while awake and rests after five idle seconds. Touch or drag to wake it. Reduce Motion disables blinking and animated sleep transitions. The onboarding artwork still waits for an explicit Continue. This update keeps the same app icon, local storage formats and access origin.

## Continuing features

The first welcome waits for Continue even with Reduce Motion. Completion migrates from Beta 4 or 5. A recently validated session restores silently during the online check. Older sessions can require a brief neutral wait. Network failures offer retry. Invalid, expired or revoked sessions require activation. See [access and privacy](ACCESS.md).

The compact chart strip groups market, interval, status, news, drawing, indicators and More. Editing reuses the strip. Changing interval or market saves the selection before loading. Beta 5 did not persist the active interval, so the first upgrade can still start at 1h. Subsequent selections persist independently of feed reconnection.

Trade World AI uses an original white robot with a calm Baymax persona and floats across the entire chart screen including panes. Drag freely or use VoiceOver position actions. The normalized position survives rotation and relaunch. The chat retains up to 40 messages including local image previews in memory across panel dismissal. Clear it with the trash button. A cold launch clears the transcript. Follow up with “15m” for the last analyzed instrument or “دوباره” to repeat. Five idle seconds start a fade to 30 percent. The panel defaults to Dari. Try “Analyze Bitcoin”, “BTC-USD 1h” or “بیت کوین را تحلیل کن”. Calculations use source OHLCV, not synthetic chart transforms. The panel analyzes the primary symbol in a grid. At least 55 closed bars are required. It shows venue, interval, bar start, data status, gaps, EMA, RSI, MACD, selected indicator samples where aligned, volume relative to the prior 20 bars and conditional range scenarios. Old data, including old replay selections and some closed sessions, can suppress the report. No trading actions.

Photos are read locally with Apple Vision, downsampled to 2100 pixels. The app looks for supported tickers, exact timeframe tokens and possible decimal labels at the right edge. It cannot infer full candles, authenticate a screenshot or reliably detect every venue. Compare the reported venue with the original. Market requests use existing providers and can fall back to an alternate venue with the same quote currency. No image or prompt goes to a hosted AI model. Automated tests exercise label parsing, not end-to-end Photos capture or OCR accuracy.

Measurement boxes follow selection. Tap away to hide, tap the saved drawing to restore. Quote rows observe their own symbols. Paper equity observes position marks. The stream batches updates and the UI caches credential availability. See [measurement results](../PROGRESS.md) for what was actually profiled.

## Crypto data

All listed crypto prices load automatically in the foreground. The overview and heatmap show 17 USD and nine USDT markets, each with its own token artwork. Open Symbols to search by name, ticker or exchange. The chart resolves to the venue shown in its header. See [provider coverage](API_KEYS_AND_LICENSING.md) for exact fallback behavior, pricing periods and limits.

## Charts

Native SwiftUI Canvas, standard glass controls on supported systems, light/dark themes, fullscreen, momentum scrolling, finger-anchored pinch zoom, axis stretch, long-press inspection, automatic bounds, log price and percentage labels. Layouts support 1, 2, 4, 9 and 16 panes. Secondary charts show candles on the selected interval. Sync shares bar count, offset and inspection time. Individual studies, drawings and alternate styles belong to the main single chart.

Candles, hollow candles, OHLC bars, line, area, baseline, volume-width candles, Heikin Ashi and close-derived Renko, range, Kagi and point-and-figure views are available. The latter views approximate price movement from sampled OHLC. They cannot recover intrabar paths. Spread uses same-currency closes with matching timestamps. Grouped intervals use an integer multiple of the selected fixed interval. Tick bars are a rolling sample. Replay scopes the chart only, hiding live indicators. Alerts, order fills and the strategy lab keep using the current source feed.

Twenty-nine drawing modes in six groups support persistent time and price anchors. Drag a tool over the chart to preview, or tap individual anchors. Select a drawing to edit, duplicate, lock, hide or delete it. Select an unlocked drawing and hold or drag an editable handle to see a 2.3× loupe in the opposite corner. The clipped lens uses the same chart frame, drawings and snapped coordinates. Tiny plots omit the lens. Release or cancel to dismiss. Use the quick bar to toggle OHLC snapping, undo or redo. Draw offers favorites, object management, color, width, line style, opacity, annotation text and one pen preset. There is no drawing count limit in the model. Large drawing libraries consume memory.

### Forecasting and Measurement

- Long Position and Short Position take entry, stop and target, then display signed price changes and the reward/risk ratio. These are drawings only.
- Position Forecast marks a manually chosen destination and elapsed time. Add scenario space reserves room to the right. Future coordinates extrapolate the last loaded bar spacing and cannot predict trading gaps.
- Bars Pattern copies the close path between two source anchors. Ghost Feed copies translucent candles. Set the third anchor to translate the original first open onto the desired starting level. Both are manual scenarios.
- Sector takes a center, radius and end direction. Price Range, Date Range and Date and Price Range use two points.
- Anchored VWAP uses volume-weighted typical prices from one anchor through the displayed history. Fixed Range Volume Profile uses two endpoints. Anchored Volume Profile runs from an anchor to the latest loaded bar. Each profile assigns volume to 24 bins by bar typical price. This approximates volume at price. It cannot recover exchange transactions. Use ordinary candles for volume and pattern tools. Missing ranges or volume are flagged.

Tap the purple bolt for headline mentions of the chart symbol. Broader context is explicitly separated. The clock opens the session timeline. Markets provides feed and calendar filters. See [coverage and privacy](API_KEYS_AND_LICENSING.md). The welcome screen uses the supplied square JPEG, a separate Earth plate, 12 source candle cutouts and the original wordmark. The 1024 opaque AppIcon is compiled into device sizes by Xcode. Reduce Motion uses a static Continue screen.

## Custom Indicator

Charts → Indicators stores the full ordered list on each change, including visibility, styles, inputs, scripts and an empty list. Use Edit to reorder or remove rows. A Beta 6 layout or template can restore studies, but the old app did not persist unsaved active changes.

Choose Custom Indicator. Validate & Preview evaluates the draft on local chart bars. Save & Run enables it on the main plot or a study pane. Tap Edit beside the saved study to revise or delete it. Start with this crossover rule.

```
input fast 9
input slow 21
let a C SMA:fast
let b C SMA:slow
plot a
plot b
buy a b crossover
sell a b crossunder
```

Each expression puts operands first. O H L C V read the current bar. C LAG1 reads the previous close. Use C RSI14 30 < or C EMA12 C EMA26 > with AND, OR or NOT. Inputs are integers 1–500. Changing the source resets input overrides. Results over zero draw BUY at the low or SELL at the high. An open bar can change. A label records the rule, with no trade or guarantee.

Execution is local and bounded to the latest 3,000 bars, 3,072 source bytes, 18 statements, 140 tokens and 48 tokens per expression. Each script allows two lines and one of each marker. No loops, future lookups, network, filesystem or system calls. This is an original language. Existing single-expression Formula studies continue to work.

## Local analysis

36 indicator choices include a custom formula and DMI lines inside ADX. Multiple instances, parameter editing, visibility, colors and templates are supported. Anchored VWAP starts a specified number of bars back. Zig Zag can revise its latest segment. The formula engine accepts space-separated postfix expressions up to 48 tokens. For example `C RSI14 EMA5` smooths RSI, and `C EMA12 C EMA26 >` emits a long/cash signal. Calculations propagate missing warmup values. No code execution or proprietary script runtime is involved.

Signals combines a rule-based guide, closed-bar pattern heuristics and a summary of indicator readings. Heuristics include swings, support/resistance, breakouts, reversal shapes, triangles, flags, pennants, wedges, RSI divergence, three-candle gaps, order-block candidates and possible liquidity zones. Explanations describe each match. These are descriptive candidates and can be wrong. There is no generative model, MCP server or calibrated confidence score.

Scans support a finite catalog, live or cached history, saved comparison expressions, AND/OR, sorting and technical metrics. Alert creation accepts simple phrases such as “Alert me when price is above 50000”. Indicator rules compare successive values across a threshold. Technical alerts follow the active chart interval. A watchlist rule expands into individual crypto rules at creation. Rules have no expiry or fixed count cap. Repeating rules have a one-minute cooldown. Foreground trades from every subscribed market drive price checks. Technical rules outside the active chart use periodic history requests. iOS decides when [background refresh](https://developer.apple.com/documentation/backgroundtasks/choosing-background-strategies-for-your-app) runs. Continuous monitoring and guaranteed delivery are unavailable.

## Simulation, storage and limits

Spot and Futures are independent local simulations. Both accept eligible USD or USDT instruments with recent exact-venue trades under 60 seconds old. Each starts with 100,000 virtual units. USD and USDT use equal demo units. No conversion, partial fills, price queue, real borrowing, wallet or broker access. Unobserved ticks while suspended cannot trigger orders.

Spot reserves cash or holdings for resting limits. It charges 10 basis points per fill and models two basis points of market slippage. Average entry includes acquisition fees. Sells release proportional cost. Open P&L uses recent marks. Stale marks suppress valuation.

Futures retains Beta 6 paper cash, history, pending orders and positions at 1× by default. New trades allow 1–20× isolated margin and optional stops and targets. Entry margin equals notional divided by leverage. The mark is the spot trade. Maintenance is 0.5% of marked value. Liquidation is an estimate before exit costs. Simulated fixed funding applies to entry notional per completed eight-hour holding period, with positive rates paid by longs. It accrues into P&L and settles on close. Collateral caps losses excluding entry fees. Limits require sufficient funds at fill time. This is a teaching model independent of any futures venue.

The strategy lab tests long/cash allocation with last-bar exclusion, next-open fills, final liquidation, costs, mark-to-market drawdown, win rate, profit factor and an equity curve.

The private library merges watchlists, journal, templates, layouts, drawings, strategies, scans and rules by ID or text. Imported alerts start disabled. Paper state, trigger history, credentials, preferences and market caches stay local. Source bars also export as CSV or JSON.

No reliable unrestricted source was configured for options chains, tradable bonds or market capitalization. No options analytics, bond screener, market-cap filter or broker orders are exposed. Optional equity, ETF, forex, index, commodity and supplemental Finnhub coverage depends on provider entitlements. The owner reported a successful Beta 1 installation on iPhone 17 Pro Max. No Beta 9 physical iPhone performance measurement, 120 Hz guarantee, long-running stream soak test or full 16-pane / 200-subscriber stress certification is claimed. See [PROGRESS.md](../PROGRESS.md) for actual CI evidence.
