# Trade World development log

## Resume here · Beta 5 in progress

Started at 9514331. Run the unchanged Beta 4 application with a repeatable Markets up/down scroll workload before optimizing. Deployment authorization for a free server has been requested. Baseline run 53186865874. Added server validation, SQL-backed sessions, limits, a dedicated Keychain item, root and background gates, explicit Continue and selected-only measurement panels. Node tests pass. Production authorization pending. Added bilingual deterministic chart assistant, on-device Vision OCR, draggable remembered chart-only button and delayed idle fade. Market and watchlist rows now observe quote cells individually. Removed repeated Keychain checks, reduced blur and shadows and isolated paper marks. Prepared DPAPI owner tooling and signed HTTPS origin discovery. Production authorization pending. Added UI checks for no automatic transition, failed activation, session relaunch, drag and fade, analysis and range dismissal. Added deterministic unit tests for commands, stale candles, OCR parsing and origin trust. Linux Worker integration passed in 53188374580 after Windows workerd failed to start. See docs/ACCESS.md for secure provisioning. Superseded queued build 53187957961 with the Worker fixes, session deadline, native glass and OCR ambiguity handling included. Next inspect CI logs and screenshots.

## Previous release · Trade World 1.0 Beta 4 published

[Direct IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.4/TradeWorld-v1.0-Beta4.ipa) · [SHA-256](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.4/SHA256SUMS.txt) · [Source](https://github.com/m-elt4f/TradeViewPro/tree/46449d3dfecd976a6b92f02df90e899ca51365d1) · [Actions](https://github.com/m-elt4f/TradeViewPro/actions/runs/53138165837)

- Release v1.0.0-beta.4 points to 46449d3dfecd976a6b92f02df90e899ca51365d1. The initial validation build 53136551203 passed 39 unit and four UI tests. The final revision added a live feed probe, forecast measurement UI test, calendar verification, feed changes, cached volume calculations, additional status support and softened welcome plate edges. Xcode 26.6 passed 40 unit/integration and five UI tests with zero failures and no skips on the iPhone 17 Pro Max simulator. The unsigned archive succeeded.
- Verified arm64 device Mach-O, build 4, version 1.0.0, Trade World display name, unchanged com.apextrade.personal.app identifier, nine ZIP entry lengths and CRCs, no profile or signature directory. Downloaded the published asset into C:\Users\moham\Downloads\TradeWorld-v1.0-Beta4.ipa. Size 4,616,298 bytes. SHA-256 `7e73dabecf66d7e321e32afa212b7eec24268024eedb2418c9f7418205bb162b` matched the Actions IPA, GitHub asset digest, checksum file and downloaded copy. No signing or installation. Public standard runner and no paid service.
- The attached 1254-square 1-Photo-1.jpg was the available approved source. The universal 1024 opaque icon retains the full artwork. The intro separates the original lettering, Earth and 12 candles, interpolating the areas under the candles on the intro plate only. Replay in Settings. The UI test exercised the static Reduce Motion path using a launch switch, Continue and relaunch. The OS accessibility switch and visual timing on physical hardware are unverified.
- Chart news, status and Markets share public sources. The runner parsed 10 CryptoSlate, 20 Fed, 25 SEC and 51 BEA news records before recency filtering. It counted 164 upcoming Census, 142 BLS and 47 BEA schedule entries before combining sources. The probe counts future dates for calendar feeds, so the past Census results feed counted zero upcoming releases. BLS returned 403 on Windows but worked on CI. A separate live MyMemory en to prs probe returned prs-AF. Unit tests reject other locales. [Coverage and limits](docs/API_KEYS_AND_LICENSING.md) include translation quotas, US holiday boundaries and OTC uncertainty.
- All 12 measurement types were checked for model round trip, hit testing and translation of anchors. Tested VWAP, profile totals and chart gesture paths including Date and Price Range with undo/redo. Inspected final simulator screenshots in build/53138165837/simulator-screenshots. The viewport benchmark averaged 5 ms per 500 calculations on 40,000 synthetic test rows. This excludes drawing, compositing and physical frame timing.
- Next physical checks belong to the owner. Confirm an in-place upgrade under the same signing identity and effective bundle ID, animation pacing, translation quality, individual tool touch behavior and frame times under live traffic. Follow main for development. Keep the tag immutable. No claim of physical-device speed, comprehensive international coverage or verified forecasts.

## Previous release · Trade World 1.0 Beta 3 published

[Unsigned iPhone IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.3/TradeWorld-v1.0-Beta3.ipa) · [Checksum](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.3/SHA256SUMS.txt) · [Tested source](https://github.com/m-elt4f/TradeViewPro/tree/846352f8a70ad85fda1b1ff0780cf8484b70583a) · [GitHub Actions](https://github.com/m-elt4f/TradeViewPro/actions/runs/53104421376)

- Tag v1.0.0-beta.3 points to 846352f8a70ad85fda1b1ff0780cf8484b70583a. Xcode 26.6 ran 35 unit and 3 UI tests on the iPhone 17 Pro Max simulator with zero failures. Test and unsigned archive succeeded. Later documentation commits leave the tested binary unchanged.
- Public download verified in C:\Users\moham\Downloads\TradeWorld-v1.0-Beta3.ipa, 1,592,192 bytes. SHA-256 `8dfe36a7aa04c97d93cbbc78c99f9fb3b336a55537242222c870f670045b01f0` matched Actions, GitHub asset digest and SHA256SUMS.txt. All nine ZIP entries passed CRC and length checks. Verified Trade World display name, version 1.0.0 build 3, arm64 iOS device binary, no provisioning profile or signature directory. No signing, device installation or paid services.
- Continued from Beta 2. Retained com.apextrade.personal.app, internal ApexTrade target, store namespace and previous drawing keys. Ink style is optional. Preserved the live market and paper trading services. Circular masks use bundled authentic artwork.
- NativeChart and ChartTouch use fractional scrolling, an anchored right bar, pinch focus, display-linked momentum, vertical scaling, inspection and separate drawing and price layers. Batched candle paths and binary searches limit rendering work. DrawingToolbarView exposes 20 tools in seven groups, favorites, style, object list, magnet and history. Direct selection supports handle and whole-object dragging.
- Early runs 53103042460 and 53103435646 failed a storage test because ISO-8601 saves whole seconds. Fixed the fixture to compare full objects at supported precision. Initial screenshots also caught an inspection price overriding plotted closes. Final screenshots confirmed independent candle closes under inspection, duplicated trend lines and circular badges.
- The simulator averaged 7 ms per batch of 500 viewport calculations on a 40,000-candle fixture across ten trials. This excludes rendering and input latency. Tests cover stable zoom, prepended history and live append, rotation and interval reprojection, hit testing, snapping, translation, persistence, UI pinch, pan, hold, trend line placement, handle drag, duplication and deletion.
- Next physical checks belong to the owner. Verify the in-place upgrade with the same effective signed identifier and team, inspect saved data and measure frame pacing on the device under live load. No measured device FPS or exhaustive per-tool device coverage. Resume development from main, keeping the published tag immutable.

## Previous release · ApexTrade 1.0 Beta 2 published

**[Unsigned iPhone IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.2/ApexTrade-v1.0-Beta2.ipa) · [SHA-256](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.2/SHA256SUMS.txt) · [Release](https://github.com/m-elt4f/TradeViewPro/releases/tag/v1.0.0-beta.2) · [Tested source](https://github.com/m-elt4f/TradeViewPro/tree/37a045622451febf58804478b5778f73f8b7c8b7) · [Actions run 53079255981](https://github.com/m-elt4f/TradeViewPro/actions/runs/53079255981)**

- The release tag v1.0.0-beta.2 points at 37a045622451febf58804478b5778f73f8b7c8b7. Bundle com.apextrade.personal.app, marketing version 1.0.0, build 2, arm64 iOS device executable. GitHub Actions generated and tested the Xcode project with Xcode 26.6 (17F113) on macOS 26. The iPhone 17 Pro Max simulator passed 30 unit tests and two UI tests with zero failures. Both test and unsigned archive actions succeeded. Later main commits affect only documentation and independent probes.
- Published the unchanged Actions IPA as ApexTrade-v1.0-Beta2.ipa. Downloaded the public URL into Windows Downloads. File size 1,545,007 bytes. SHA-256 `6e87c8574548baf50f8a4c3c00d5b0024a3abdbaf63c2179d01d833cdd3b9467` matched the source artifact, GitHub asset digest, published checksum file and final download. Checked all nine archive entries against their lengths and CRC32, the binary property list, executable, asset catalog, icon license and absence of a provisioning profile or signature directory. No application signing or paid service was used.
- Local ignored files under build/53079255981/ include the Actions artifact, the release file and notes, checksum and simulator screenshots. Inspected portrait and landscape charts, tools, chart controls, automatic Markets prices, heatmap and watchlist. UI images showed Kraken and Coinbase sources, distinct logos, live and REST statuses. The public release survives Actions artifact expiration. The earlier Beta 1 release remains accessible.
- The download and development request is complete. Physical-device testing and signing of Beta 2 remain with the owner. No claims of full hardware testing, sustained connection reliability under all network conditions, or testing optional paid or key-gated entitlements. No additional release is due until new changes. The workflow succeeded with a GitHub notice about the Node runtime of checkout/upload actions. Check current supported action versions when next maintaining CI.

## Beta 2 implementation and verification

Beta 1 was installed on the owner's iPhone 17 Pro Max. The owner confirmed the native interface works and reported Binance HTTP 451 and missing automatic quotes. Replaced the blocked venue with public Coinbase and Kraken data. Kept the free public runner and unsigned workflow.

- Confirmed the Coinbase products and Kraken AssetPairs lists for 17 USD and nine USDT assets. Coinbase has no BNB-USDT match. Verified bulk quote schemas and Kraken result-key aliases. Catalog and build number updated. Keep saved Binance references limited to same-quote navigation. Never route legacy orders to another venue.
- Public smoke probe scripts/check-markets.mjs passed all 51 prices, both WebSocket subscriptions (25 Coinbase, 26 Kraken), live trades, historical BTC-USD OHLCV at all source intervals and both recent-trade endpoints. No credentials required. Included Web3Icons 4.1.1 attribution in app resources.
- Implemented snapshot seeding, foreground market streams, automatic venue resolution, per-venue caching, retry and active chart recovery. Added second bars from real trades. Fixed stale delete bindings for indicators/alerts and execution price at simulated close.
- First CI checkpoint 24705cc is [run 53078573131](https://github.com/m-elt4f/TradeViewPro/actions/runs/53078573131). This earlier build passed before the final audit fixes. The expanded node scripts/check-markets.mjs --all probe passed one-minute history for all 51 distinct venue products as well as both WebSocket subscriptions, source intervals and trade history.
- The audit covered chart tools and layouts, analysis, alerts, paper fills and valuation, journal input, position sizing, watchlists, depth, scanner, optional data and private library import. Preserve venue-bound orders. The legacy venue cannot provide a mark, so affected simulations are paused and old alert toggles are disabled. Journal entries require numeric prices and size. No paid services, device signing or real trades.
- Independent Node live test scripts/check-live-intervals.mjs passed both venues with BTC/USD candles and live executions across 1s, 1m, 3m, 5m, 15m, 30m, 45m, 1h, 2h, 4h, 1D, 1W and 1M. Each connection was closed and reopened. Observed 10 Coinbase and 25 Kraken executions in this probe. This exercises live inputs separately from the Swift test fixtures. Initial simulator screenshots confirmed auto-loaded prices without symbol selection, both venue names, session periods, per-token artwork and an active BTC candle chart.

## Previous release · v1.0.0-beta.1 published

**The tested release is [v1.0.0-beta.1](https://github.com/m-elt4f/TradeViewPro/releases/tag/v1.0.0-beta.1), built from 3554afd655bbdbf8951b2b1a9bfb4a21aec79ac8.** The Beta 1 record below is historical. Use the current section at the top for Beta 2.

- [Public IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.1/ApexTrade-unsigned.ipa) · [SHA256SUMS](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.1/SHA256SUMS.txt) · [Successful CI](https://github.com/m-elt4f/TradeViewPro/actions/runs/53075033739)
- Local deliverables are under build/release/ in the Windows workspace. IPA, SHA256SUMS.txt, release.md and screenshots/{Portrait,Landscape,Tools,Controls}.png are ignored by Git. If the workspace is replaced, the release IPA and digest remain on GitHub. CI attachments have limited retention.
- No uncommitted app changes are required to reproduce the release. Review git status --short --branch, git log -5, git fetch origin main and gh run list --limit 5 before continuing. Never force push. The earlier Expo repository at ef92565 is preserved under Legacy/Expo. The original workspace supplied the SwiftUI baseline.
- The budget is zero. The standard macOS runner is enabled for the public repo only. No paid API, account registration, device profile, signing secret or real trade was used. Windows lacks the iOS SDK. No test was performed on physical hardware.
- [Feature matrix](docs/FEATURES.md) · [Sources](docs/API_KEYS_AND_LICENSING.md) · [Installation](docs/INSTALLATION.md) · [Architecture](docs/ARCHITECTURE.md)

### Next engineering work, in order

1. Expand UI automation beyond navigation and rotation. Test drawings after time/price scale changes, entry, exit and cancellation on the simulator, replay boundaries, offline restart and invalid library import. Exercise the latest hardware for 120 Hz frame time, thermal load, battery and memory only when authorized and available.
2. Stress 16 simultaneous charts, 200 logical consumers and 1,000 price plus 1,000 technical rules. These are design goals, not certified throughput. Test reconnection and missed-trade recovery with transport fault injection. The current tests verify delay bounds, decoding and duplicate removal. They do not simulate network partitions.
3. Improve tick continuity and gap reconciliation on reconnect. Primary OHLC data and secondary panels can be missing prints. Cached REST snapshots can lag live observations. Backfill is manual and conditional on exchange availability. Recheck aggregation at paging boundaries and long-running tape rollover. The 40,000-bar test is a fixture, not evidence that every venue supplied 40,000 rows.
4. Extend per-pane styles, custom intervals and study panes. Improve approximation testing for price-derived chart types and pattern candidates. Review import validation, drawing template management, and optional API entitlements. No broker, external AI, server or premium asset feed should be added.
5. For the next change, edit in small increments, update this log, commit and push. Follow the new run with gh run watch RUN --exit-status and gh run view RUN --log-failed. The simulator can take more than ten minutes to start and run. Avoid cancelling solely due to startup time. The workflow can publish a new prerelease via its explicit publish input when authorized. Use a new tag and keep prior releases intact.

## Historical checkpoints

Earlier next-step notes are chronological. The resume section and final release verification supersede them.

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

## Checkpoint 8 · documentation and release checks
- Replaced outdated claims with implementation boundaries, actual provider attribution and time semantics, free Personal Team signing instructions, architecture and feature matrix. Added a local validator for ZIP structure, arm64 Mach-O type, iOS device platform and SHA-256.

## Checkpoint 9 · first verified IPA
- [Run 53074075014](https://github.com/m-elt4f/TradeViewPro/actions/runs/53074075014) succeeded on macOS 26, Xcode 26.6 build 17F113. Commit dfc78a5 passed 21 unit tests and one UI test on the iPhone 17 Pro Max simulator. The Release archive succeeded. Downloaded the IPA and four XCUI captures into build/53074075014. Portrait shows the Coinbase chart with live prints, EMA, volume and RSI.
- Local validation passed. IPA bytes 1,318,568. Device arm64 executable bytes 1,652,608. SHA256 7800052CCB7B758ED2DC8F7CC2D43696E364BB080ACEBB5B235833D22EC4896D. No profile, unsigned. No hardware installation.
- Public endpoint checks from Windows confirmed BTC-USD Coinbase and BTC/USD Kraken OHLC schemas, plus actual Coinbase match and Kraken trade messages with IDs and sizes. No account or paid calls. No direct Binance or optional key-provider integration test.

## Checkpoint 10 · release verification

- Application commit 3554afd, job 164351250095, workflow 53075033739. Xcode 26.6 build 17F113 on macOS 26. CI succeeded in 11m54s. The earlier intermediate job 53074707670 tests a superseded revision. Its status is independent of this release.
- 24 unit tests passed with zero failures. Two alert, three chart transformation, nine integration, three simulated trading, two storage/model and five indicator tests. One XCUI test passed with zero failures. It launched the iPhone 17 Pro Max simulator, checked chart controls and orientation, visited Tools, returned to Charts and opened controls. Four screenshots exported. The landscape capture shows the Flow toolbar, volume and RSI.
- Integration coverage includes venue parsing and invalid OHLC rejection, UTC tick rollover, offline storage round-trip, retry bounds, cost accounting, next-open signals, profiles and book updates, scan/rule checks, 50 study instances and a 40,000-row axis/EMA fixture with clock and memory metrics. These are targeted checks, not live-trading certification.
- Device-targeted Release archive succeeded. CI checked the Payload structure, bundle metadata and executable permissions and tested the ZIP. Downloaded the Actions artifact. scripts/verify-ipa.ps1 confirmed a 64-bit arm64 Mach-O, iOS device platform, asset catalog and absence of an embedded provisioning profile. Executable size 1,891,184 bytes. IPA size 1,436,181 bytes.
- Published the exact tested IPA and checksum as a prerelease. Downloaded the public URL independently to build/53075033739/public-download.ipa and verified the local artifact, GitHub asset digest and download agree. SHA-256 c4cdcbf6081591a59c201d0a4ef50a3dd0f8bcb9865b0227e145253d3aad1d39.
- The IPA is unsigned. No phone installation, background-delivery guarantee or physical-device performance claim. No supplied credentials were needed. GitHub reported a runtime deprecation warning for checkout and upload-artifact v4 running under Node 24. Both completed successfully. Review action versions at next CI maintenance.
