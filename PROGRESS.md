# ApexTrade development log

## Resume here
- Windows workspace on main, upstream m-elt4f/TradeViewPro. Use git status, git log -5 and gh run list --limit 4 before starting. Fetch origin before pushing. Never force push. Check gh run view RUN --log-failed for compiler or simulator failures.
- The original GitHub tip ef92565 was a separate Expo shell. Its seven files are preserved in Legacy/Expo outside the iOS target. This workspace supplied an uncommitted SwiftUI project. The first checkpoint integrates both trees.
- $0 only, public standard GitHub macOS runner, no signing credentials, no real trades, no synthetic market prices. No local Xcode on this Windows host. Only count a build after CI, tests, device archive and IPA validation succeed.
- Next: inspect first CI run. Replace embedded web chart with SwiftUI Canvas, verify provider symbols, candle rollover, cache, drawings and fills. Then add analytics, replay, order flow, expanded tests and simulator captures. Download and verify the final artifact. Keep this file current in each checkpoint.

## Checkpoint 1 · integration
- Configured iPhone target, Swift 5 language mode, adaptive refresh opt-in, stable Xcode on macOS 26, dependency resolution, iPhone 17 Pro Max simulator tests and release packaging. Suppress intermediate prereleases. Build and feature claims from the supplied README are unverified.
- Remaining scope follows the user brief sections 3–17. Release, performance and device checks are pending.

## Checkpoint 2 · feeds
- First CI run 53072756881 attempt 1 failed in the supplied ChartWebView.Context initializer. Remove that bridge in the next chart commit.
- Added per-exchange shared trade streams with resubscription, bounded backoff and de-duplication, real trade sizes, UTC rollover, venue-specific cache keys, validation, REST throttling, Kraken, and optional paged history. Coinbase BTC-USD is the initial market. Removed silent USD/USDT substitution.
- Next: wire history and native chart controls. Check compiler diagnostics, test decoding, bucket boundaries, stale results and paper fills. No release yet.

## Checkpoint 3 · native charts
- Feed commit 65287a2. Removed the HTML, JavaScript and WebKit renderer. SwiftUI Canvas now uses a visible slice, time-based drawings, live grid subscriptions, synchronized zoom and inspection, scale controls, saved layout restoration, CSV/JSON exports, tick grouping and replay. Native glass pills on iOS 26.
- Grid displays candles with main-pane studies. Replay hides live overlays. Price-derived charts are approximations from OHLC data. Need accuracy/performance coverage, automated UI captures, and final build verification.
- Next: check new Actions run, then indicator extensions, local analysis, screening, order flow, alerts, paper execution and strategy tests.

## Checkpoint 4 · formulas, costs and QA
- Native chart commit 154fc59 triggered run 53073645896. Added 15 studies (36 types including user formulas), series chaining, strategy library, next-open backtests, configurable impact and fees, net paper accounting and fresh-price guards.
- Added iPhone UI tests with portrait and landscape screenshots, parsing, formula, fill, 40k viewport, latency/memory, reconnect delay and cache tests. Never infer test success from source alone.
- Next: verify CI. Add pattern explanations, order flow and custom scan tools. Fix repeat and crossover semantics, foreground watchlist refresh and optional notifications.

## Checkpoint 5 · scanning and alerts
- Commit dfc78a5 added formulas, UI automation and costs. Run 53073645896 exceeded five minutes in simulator tests and was superseded by run 53074075014. Inspect cancelled logs for the bottleneck.
- Added saved technical scans, custom comparisons with AND/OR, EMA trend, ATR%, MACD histogram, 20-bar breakouts, watchlist rule expansion, indicator crossings, shared per-symbol calculations, repeat throttling and current quote checks. Alerts require fresh crypto quotes. Background refresh is best effort.
- Next: resolve CI errors, add rule-based patterns and price-volume analysis, run expanded QA and release.

## Checkpoint 6 · analysis and flow
- a2d3c82 covers scans and alert logic. Run 53073645896 logged all 15 original tests passing shortly before cancellation, no device archive confirmed.
- Added closed-bar swing and candlestick heuristics, explanatory guide, chart markers, visible/fixed/UTC session profile and TPO, 70% value area, observed trade delta and footprint, Coinbase/Binance depth and Kraken snapshots. Historical candle profile is explicitly estimated. No prediction scores.
- Next: inspect run 53074075014 and screenshots, correct remaining CI issues. Add targeted tests, verify final IPA and document limitations.

## Checkpoint 7 · portability and data integrity
- Last remote app commit 6d1104f. Added library JSON merge/export (free of credentials, imported rules disabled), Favorites, separate same-currency spread snapshots, atomic paper state migration, Keychain error reporting, UTC VWAP, displaced Ichimoku, and destructive reset confirmation. Restricted new paper tickets to supported crypto.
- CI queue: inspect 53074075014 (earlier expanded testing), 53074707670 (flow, additional tests and simulator warmup). Verify latest code separately before release.
