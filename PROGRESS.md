# Trade World development log

## Beta 12

Based on 8ba1fa2. Added independent planning time coordinates, bounded panning, scale pinning, ProMotion policy and a simulator cadence histogram. Beta 11 baseline run 53340439434. Adopted Chart tools detents, compact row insets and a shared charcoal background. Added future-space, menu geometry and detent interaction tests. First test run 53349038638 passed 74 core tests, planning edits and both detents. The session tap failed during initial feed loading. Repeated simulator login attempts hit the local rate limiter. Kept the limiter unchanged, stabilized the status control and wait for keyboard readiness. Added clearance around active indicator switches after visual review. Verification pending.

## Beta 11

[Released v1.0.0-beta.11](https://github.com/m-elt4f/TradeViewPro/releases/tag/v1.0.0-beta.11) from 8ba1fa2e4bebb78a0cb7f93cbcead5c8ddca52f9. [Final run 53340439434](https://github.com/m-elt4f/TradeViewPro/actions/runs/53340439434) passed 72 unit/integration and 13 UI tests on iPhone 17 Pro Max without skips, retries or failures. The separate local Node access regression passed. The first job lacked a runner. Preliminary run 53335539379 needed one retry on the lock switch. Isolated the native toggle and waited for its accessibility value. The final run also verifies Tools and Settings navigation bar heights.

Downloaded the public TradeWorld-v1.0-Beta11.ipa to Windows Downloads. SHA-256 ea4bc7d2118df8cfe9bd78c54152eca1b2777a9385c33e7c372e70a6d51ce055 matched the CI artifact, GitHub digest and SHA256SUMS.txt. Verified 3,306,624 bytes, nine CRCs, unsigned arm64 iOS device Mach-O, 100755 permissions, 1.0.0 build 11 and com.apextrade.personal.app. Compared with Beta 10 icons, minimum OS, paths and permissions. Public key and onboarding identifiers retained.

| Same simulator workload | Beta 10 (53306513741) | Beta 11 final |
|---|---:|---:|
| Dense overlay, 20 steps, ms | 24 | 27 |
| Viewport, 500 operations, ms | 2 | 1 |
| EMA40, 40,000 closes, ms | 9 | 7 |
| Peak physical memory during EMA, kB | 112400 | 115002 |
| Markets drag/deceleration, s | 2.473 | 2.485 |
| Two swipes, automation s | 6.032 | 6.195 |
| Pinch, pan and crosshair, automation s | 8.590 | 7.510 |
| More to accessible sheet, mean s | 2.993 | 3.074 |
| Chat to accessible reply, s | 1.849 | 2.095 |
| Callback intervals above 50 ms | 101/1367 | 80/1257 |
| Longest callback interval, ms | 1093 | 1387 |

The dense test projects 96 anchors and four series. Its relative standard deviation was 17.9% in Beta 10 and 23.1% in the final build. The preliminary Beta 11 run measured 18 ms. Hosted-runner variation precludes a general speedup claim. The label pass borrows occupied rectangles once per placement, the loupe bounds its candle iteration and visible series use two binary searches. Indicator formulas stayed unchanged. Journey-wide callback measurements include automation, idle time, transitions and system work. They cannot pinpoint the longest stall or measure device FPS. Next investigate long gaps with Instruments on hardware. No device, energy or exhaustive accessibility testing. See [reviewed images](docs/FEATURES.md#beta-11). Local evidence under build/53340439434.

## Beta 10

Released [v1.0.0-beta.10](https://github.com/m-elt4f/TradeViewPro/releases/tag/v1.0.0-beta.10) from 9766d39f74b73a549e1bb38f64c4b3d121219a22. [Run 53306513741](https://github.com/m-elt4f/TradeViewPro/actions/runs/53306513741) passed 70 unit/integration and 13 UI tests without failures, skips or retries. Node access tests also passed. Downloaded TradeWorld-v1.0-Beta10.ipa from the public release to Windows Downloads. Local SHA-256 matches CI, GitHub and SHA256SUMS.txt at 0916b3beaa51c103733077213f5610ee6107d48b4da11174afeec16360b13ef9. Verified 3,280,039 bytes, all nine CRCs, unsigned arm64 Mach-O 100755, 1.0.0 build 10, com.apextrade.personal.app and unchanged Beta 9 icons, deployment target, production origin configuration and file permissions.

| iPhone 17 Pro Max simulator | Beta 9 release 53274987493 | Beta 9 reprofile 53300240331 | Beta 10 final 53306513741 |
|---|---:|---:|---:|
| 20 dense chart steps, ms | not sampled | 61 | 24 |
| 500 viewport operations, ms | 7 | 5 | 2 |
| EMA40 on 40,000 closes, ms | 16 | 16 | 9 |
| Peak physical memory during EMA test, kB | 111958 | 115792 | 112400 |
| Markets drag/deceleration, s | 2.489 | 2.495 | 2.473 |
| Two-swipe automation, s | 6.365 | 7.345 | 6.032 |
| Pinch, pan and crosshair automation, s | 6.842 | 10.881 | 8.590 |
| Chat to accessible reply, s | 1.762 | 1.787 | 1.849 |
| Display callback gaps over 50 ms | 61/1347 | 92/1295 | 101/1367 |
| Longest callback interval, ms | 833 | 1269 | 1093 |

The reprofile used unchanged app sources and added the same 96-anchor, four-series calculation benchmark as Beta 10. It skipped one live news/calendar source check. Final Beta 10 passed that check. Hosted runners vary. The viewport measurement had 52% relative standard deviation. The probe covers the automation journey including menus, system work and idle time. It cannot attribute UI stalls to individual gestures. No device FPS or battery measurement. Next investigate remaining gaps on hardware with Instruments. Reviewed dark and light positions, lock, measurement selection, landscape, market and trade views, English/Dari responses, missing data and follow-ups. Automatic candle placement was checked with geometry tests. No exhaustive VoiceOver or physical-device validation. See docs/FEATURES.md for migration, chart tick and rule-based language limits.

Run 53304153345 passed all 70 core tests. UI range deselection failed because the rotation test left a short position at the later tap location. Confirmed via the drawing.ratio accessibility element. Added test cleanup and explicit ratio-lock verification. Reviewed both languages, unavailable replies, light landscape and dense position screenshots. Baseline 53300240331 averaged 61 ms dense, 5 ms viewport and 16 ms EMA.

The first candidate failed compilation in Formula.swift. Restored the original signature and kept close-state capture in the private implementation. Full CI required.

Added structured bilingual responses and direct topics, selected controls and contrast updates, adaptive axis slots, a single-frame cache, same-bar RSI updates and tests. Access Node suite passed locally. Beta 9 baseline run 53300240331 and first build 10 simulator pass pending.

Implemented Body and Full Candle modes using real interval anchors and chart-space handle projection. Added shared TP/SL geometry, axis collision slots and a per-drawing ratio editor with optional lock. Pending unit/UI checks, responses and benchmark comparison.

Baseline uses released code, 96 anchors, four EMA overlays and 20 viewport steps. Running the full existing workflow with one additional benchmark.

## Beta 9

Released v1.0.0-beta.9 at 53c0c367d120c51977cb6d1af792a71883369047. [Final run](https://github.com/m-elt4f/TradeViewPro/actions/runs/53274987493) passed all 63 core/integration and 12 UI tests on iPhone 17 Pro Max simulator without retries. Node access check passed. Reviewed same-revision screenshots including dense drawings, risk, practice, comparison, English and Dari chat and landscape. No physical device, full VoiceOver or exhaustive light-mode verification.

Verified public TradeWorld-v1.0-Beta9.ipa in Windows Downloads against CI, published checksum and GitHub digest. 3,221,195 bytes, SHA-256 41230927db6fd0742cb9f9aa7e0cc4c9593baad715a4f44eeac668d19de27f33. Checked all nine archive CRCs, 1.0.0 build 9, unsigned arm64 executable 100755, production configuration and Beta 8 bundle, icons and platform compatibility.

| Simulator workload | Beta 8 · 53259403275 | Beta 9 · 53271736718 | Beta 9 · 53274987493 |
|---|---:|---:|---:|
| 500 viewport steps, ms | 5 | 9 | 7 |
| EMA40 over 40k closes, ms | 12 | 16 | 16 |
| Peak physical memory in EMA test, kB | 115710 | 113334 | 111958 |
| Markets drag/deceleration, s | 2.483 | 2.477 | 2.489 |
| Markets two-swipe test, s | 7.726 | 7.271 | 6.365 |
| Pinch, pan and crosshair automation, s | 7.901 | 17.552 | 6.842 |
| Chat to accessible result, s | 1.877 | 1.989 | 1.762 |
| Display callback gaps over 50 ms | unmeasured | 101/1482 | 61/1347 |
| Longest interval, ms | unmeasured | 3294 | 833 |

The first run of this revision passed 74 with one external feed skip after network timeouts. The repeat recovered live coverage. Hosted runners vary substantially. Callback sampling spans the UI journey including automation and sheets. It cannot isolate dropped frames during gestures. CPU microbenchmarks were slower than Beta 8. Next profile dense gestures with Instruments on a physical phone before drawing conclusions about sustained smoothness or energy. See docs/FEATURES.md for practice assumptions and data limits.

Run 53269125567 passed 63 core and 12 UI tests. Verified unsigned device package and reviewed screenshots. Viewport average 8 ms vs 5 ms baseline. Removed redundant frame allocations, tightened visible extent and label collision loops, and added a simulator-only cadence probe for the gesture test. Recheck before publishing.

Run 53268199113 stopped during compilation in SmartAnalysis. Split SwiftUI expressions and async loaders. No tests or archive from that run.

Added seven focused core tests and a combined UI journey for analysis, comparison, replay, ledger and dense position editing. Improved light-mode contrast, adaptive quote typography and chart label access. Local Node access test passed. Awaiting GitHub Actions and screenshot review.

Added current and strict-venue interval analysis, temporary highlights, bilingual explanations, follow-ups, isolated historical practice and incremental same-bar EMA. The full Signals engine now runs when its panel is open. Build version 9. Next validate with focused tests and screenshot review.

Checkpoint from Beta 8. Baseline run 53259403275 averages 5 ms viewport math, 12 ms large viewport, 115710 kB peak, 2.483 s Markets drag/deceleration. Found independent text passes, full plot loupe candle generation and repeated study work. Added priority layout, source wick placement, directional TP/SL and drawing-based risk sheet. Pending analysis, replay, tests and verification.

## Beta 8

Published [Beta 8](https://github.com/m-elt4f/TradeViewPro/releases/tag/v1.0.0-beta.8) from 8bda35753d539374eb212dd02434e5dfefe33f08. [Final CI](https://github.com/m-elt4f/TradeViewPro/actions/runs/53259403275) passed 56 core and 11 UI tests with zero failures, retries or skips, plus the Node access regression. Reviewed all 34 captures including the rotated chart, onboarding, controls, symbol search, status, Markets sections, Watchlist, Tools, Settings, both tickets, script preview, drawing selection, chat in both languages and keyboard. Corrected order action size, sheet wrapping and language test confirmed.

Simulator XCTest averages were 5 ms for the viewport math workload, 12 ms for the 40k viewport test and 2.483 s for the Markets scroll gesture with deceleration. Chat submit to accessible reply took 1.877 s. These include simulator or automation overhead. No device FPS, energy measurements, signed upgrade test, exhaustive Dynamic Type matrix or end-to-end Photos import test. Access tests use simulator fixtures. No production service changes.

Verified [public IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.8/TradeWorld-v1.0-Beta8.ipa) and [checksum](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.8/SHA256SUMS.txt). Downloaded 3,097,331 bytes into Windows Downloads. SHA-256 eec32debaa68d544379fd61396a4c607026ba7d32e343582a02166baa92bb5c9 matched CI, release digest, manifest and fresh download. All nine entries passed CRC and length checks. Unsigned iOS arm64, executable 100755, com.apextrade.personal.app 1.0.0 build 8. Verified Beta 7 platform, icon PNGs, bundle identity and permissions match. No signing or installation performed. Earlier build notes follow.

First CI run 53257028800 passed 56 core tests. Chat follow-up failed twice because the test supplied a launch-domain override for the language preference. The hierarchy confirmed two Dari replies. Removed the override and check both language labels. Visual review caught an oversized order button in list layout and single-line news and market status text inherited from the chart. Fixed and added button sizing checks. Rerun required.

Local access regression passed. Added two UI cases plus assertions and screenshots across existing navigation tests. Next check this commit’s macOS run, review captures and verify the unsigned archive before publishing.

Build 8 UI checkpoint. Shared surfaces, tokens, adaptive trade header, confirmation dialogs, adjustable indicator rows, sleeping robot, chat and first-install choreography are in place. Pending simulator tests, screenshot review and archive verification. No session, data schema or icon changes.

## Beta 7 · published and downloaded

[Release](https://github.com/m-elt4f/TradeViewPro/releases/tag/v1.0.0-beta.7) points to eaba88fa3b6c31100dd553fe3941b48ae1f64c06. [CI](https://github.com/m-elt4f/TradeViewPro/actions/runs/53251970103) completed the iPhone 17 Pro Max simulator run with 56 unit/integration and 9 UI passes, no failures, skips or retries. The local Node gate test passed separately. Reviewed captures of the main chart, measurement, editor preview over 350 bars with crossover labels, both demo modes, Markets, Watchlist and Dari chat. The UI test drags a range handle and checks release dismissal. The live lens appearance during contact still needs hands-on verification.

Markets scrolling/deceleration averaged 2.498 s over three swipe pairs versus 2.478 s on Beta 6. Wall time averaged 8.091 s versus 6.330 s. Viewport math averaged 0.008 s versus 0.005 s. The 40,000-bar benchmark averaged 0.016 s with 109,140 kB peak physical memory. The median More automation sequence took 3.261 s, the combined pinch/pan/hold took 14.455 s and chat submission through accessibility response took 2.546 s. Simulator host variability and XCTest waits prevent a device FPS or improvement claim.

The public IPA saved in Windows Downloads is 3,041,440 bytes. SHA-256 4e5334b7bd63a4e3857289e29129d30812fdb83f2b95be4814e46405a5f0b065 matched the CI artifact, GitHub asset digest and published SHA256SUMS.txt. Verified all nine ZIP entry sizes and CRCs, arm64 device Mach-O, executable 0755, unsigned state, 1.0.0 build 7 and com.apextrade.personal.app. Matched Beta 6 archive paths and permissions, minimum OS, device family and compiled icon PNGs. The production Worker and discovery files remain unchanged. No owner code or session was used.

Next hands-on checks after a same-identity upgrade are actual local library and Keychain continuity, long-running streams, loupe positioning near screen edges and energy and frame pacing. Optional Twelve Data entitlements were not tested. See [features](docs/FEATURES.md), [sources](docs/API_KEYS_AND_LICENSING.md) and [access](docs/ACCESS.md).

### Implementation checkpoints

Run 53251286586 failed type checking a chained mark label. Split the futures row from the activity list. Documented code limits, data provenance and online validation. Checked 12 Kraken FX ticker keys, 250 Treasury observations in the 2026 feed and 523 Valet observation rows. Local invite handler suite passed. Production signed URL verified and returned HTTP 401 to an empty validation request.

Run 53250708573 caught an actor-isolated property access in the loupe. Moved draft generation outside the rendering helper. Gold API XAU and XAG snapshots verified over HTTPS. Kept sampled history distinct from exchange bars and excluded it from order fills and AI. Strengthened malformed price rejection, edited script controls and locked cached validation after online failures.

Implemented chart rule editor, chart markers, spot reservations, separate futures ledger using the existing paper_v2 store, per-position margin, funding and loss caps. Added regression tests for persistence, validation, market mapping, accounting, scripts, editor and trading UI, and long press handles.

Added verified Kraken FX pair keys, group filters in shared symbol search, optional Twelve Data identity checks, Treasury XML and Bank of Canada Valet. Checked real API payloads for EUR/USD, CEER and yields. Daily publications use line view. International benchmarks require matching data and may be unavailable.

Local checkpoint. Keychain receipt migrates legacy tokens on successful validation. Five-minute recency guard, immediate foreground validation, hard expiry timer and online denial retained. Persist indicator configs on mutation. Added handle loupe and original robot.

## Previous · Beta 6 published

[Release](https://github.com/m-elt4f/TradeViewPro/releases/tag/v1.0.0-beta.6) at 5587e62fbf4623c1cca48a328dd03005660ed41c. [Final CI](https://github.com/m-elt4f/TradeViewPro/actions/runs/53239955635) passed 49 unit/integration and 8 UI tests on iPhone 17 Pro Max simulator without retries or skips. Reviewed portrait and landscape captures and compiled icon. Tests include 5m tab/resume and 15m cold relaunch, all 13 interval round trips, local invite integration and session restoration. Production discovery signature verified and empty session denied with HTTP 401. No production invite used for these tests.

Public IPA downloaded to Windows Downloads. All 9 archive entries passed length and CRC checks. Unsigned arm64 iOS device build 6, com.apextrade.personal.app, 2,903,527 bytes. Actions artifact, public download, release digest and checksum agree on SHA-256 c38f238083a01ec6f584d7ac3afedb3ec6c9cb1609572e6ac3d67a0b25984189.

### Simulator measurements and remaining checks

Viewport calculation benchmark averaged 0.005 s. Three Markets swipe pairs measured 2.478 s scrolling/deceleration and 6.330 s wall time versus Beta 5 at 2.511 s and 6.073 s respectively. Results are mixed. XCTest logs measured a median of 3.724 s from More to accessible sheet across five samples, 9.003 s for the pinch, pan and held crosshair sequence and 2.106 s from chat submission to accessible result. These include automation waits and simulator overhead. They cannot establish touch latency, frame rate or a general speedup.

Next device checks after signing with the previous identity and entitlements include an in-place upgrade with existing data and Keychain, Photos OCR accuracy, live frame pacing, energy and thermal behavior. No physical-device performance claim.

### Implementation history

Restored the existing remote history at 1168fc3 after finding the original folder absent. No changes to Worker, pinned public key, signed origin, Keychain service or bundle ID. Restore state stays neutral until validation, retaining the parked application environment. Introduced permanent onboarding state from builds 4/5, removed skip and settings replay. Store interval and market before fetching candles. The supplied square JPEG SHA-256 8e23a2c4f85ada1992d969b2aaef0b0e164250d70f3b1b2ab69f2f2fa0a9bbf2 is the sole source of the opaque 1024 universal app icon. Compact single-row Charts, contextual drawing controls, chart-wide free drag, English/Dari conversational follow-ups and bounded local thumbnails added. Updated unit and UI coverage. First simulator run 53236748314 compiled, passed all 49 unit tests, uncovered unreliable hit testing in native popup menus. Switched More to a grouped sheet and timeframe selection to a sheet grid. Verified signed production discovery, unchanged backend and denial of empty sessions.

## Previous · Beta 5 published and production activation verified

[IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.5/TradeWorld-v1.0-Beta5.ipa) · [Checksum](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.5/SHA256SUMS.txt) · [Build](https://github.com/m-elt4f/TradeViewPro/actions/runs/53213482575) · [Worker](https://github.com/m-elt4f/TradeViewPro/actions/runs/53188944158)

- v1.0.0-beta.5 points to e0aad55c10cab18003162adc1d84b49aa81d1c52. Attempt one had no runner. Attempt two passed 44 unit/integration and seven UI tests, zero failures, skips or individual retries, on an iPhone 17 Pro Max simulator. Xcode 26.6 archived the unsigned arm64 device app. Inspected Welcome, Access, Session, Research, Markets and range screenshots. Simulator artifacts under build/53213482575.
- Public download verified in C:\Users\moham\Downloads\TradeWorld-v1.0-Beta5.ipa. 4,715,059 bytes. SHA-256 51ab8f639b7bd9d519feaa40b89743823971ba32eae6e4515a94b973778ab036 matched the build, asset digest, public checksum and downloaded IPA. All nine lengths and CRCs, Mach-O device platform, executable, identifier com.apextrade.personal.app, version 1.0.0, build 5 and absence of signature, simulator credential and provisioning profile checked. No icon or artwork changes. No signing or installation.
- Cloudflare Wrangler OAuth succeeded. Account subscriptions were empty, no existing Workers and no subdomain. Created tradeworld-melt4f.workers.dev and deployed trade-world-access on free SQLite Durable Objects. TLS became available after initial provisioning. Disposable live activation and validation returned 200, invalid activation 401, admin route 404. Republishing without that invite caused both session validation and reactivation to return 401. No disposable invite remains. Signed the HTTPS origin with the DPAPI-protected key matching the published IPA. No new device build. Public discovery check passed against the key in e0aad55. HTTPS rejected missing session and GitHub digest matched Downloads. The first activation immediately after publishing the owner catalog returned HTTP 401. The owner re-entered the invite privately and the keyed hash matched the existing entry. The same deployment then returned HTTP 200 for activation, session validation and logout. The logged-out token returned 401. The owner invite remains active. No code or session was placed in source or release assets. Rechecked the nine IPA entries, release digest and signed discovery record. The local server regression test passed. Live verification was an HTTPS client check, separate from simulator coverage. Physical installation, signed upgrade and login on the phone remain untested.
- Three up/down Markets swipe pairs on Apple Silicon hosted simulators. Beta 4 baseline 53186865874 clock 6.203 s, scroll and deceleration 2.480 s. Final Beta 5 clock 6.073 s, scroll and deceleration 2.511 s. Viewport math averaged 0.008 s on final run. Mixed timing changes within ordinary runner variability. No demonstrated improvement in frame delivery. Pending frame hitch profiling on device across all screens, battery and thermal testing, real screenshots and signed in-place upgrade verification.

### Beta 5 engineering history

Started at 9514331. Run the unchanged Beta 4 application with a repeatable Markets up/down scroll workload before optimizing. Deployment authorization for a free server has been requested. Baseline run 53186865874. Added server validation, SQL-backed sessions, limits, a dedicated Keychain item, root and background gates, explicit Continue and selected-only measurement panels. Node tests pass. Production authorization pending. Added bilingual deterministic chart assistant, on-device Vision OCR, draggable remembered chart-only button and delayed idle fade. Market and watchlist rows now observe quote cells individually. Removed repeated Keychain checks, reduced blur and shadows and isolated paper marks. Prepared DPAPI owner tooling and signed HTTPS origin discovery. Production authorization pending. Added UI checks for no automatic transition, failed activation, session relaunch, drag and fade, analysis and range dismissal. Added deterministic unit tests for commands, stale candles, OCR parsing and origin trust. Linux Worker integration passed in 53188374580 after Windows workerd failed to start. See docs/ACCESS.md for secure provisioning. Superseded queued build 53187957961 with the Worker fixes, session deadline, native glass and OCR ambiguity handling included. Beta 4 scroll baseline 53186865874 measured 2.480 s drag and deceleration, 6.203 s clock over three up/down pairs. The scroll case passed. The separate navigation case failed to terminate a simulator process. Worker main run 53188944158 passed. GitHub could not allocate an arm64 runner in 53188944269. Switching to a standard Intel macOS 26 host. Interpret any comparison as cross-host observations only. Intel run 53191451972 spent over 14 minutes on project generation. Pinned the verified official universal XcodeGen 2.49.1 ZIP by SHA-256 to avoid Homebrew setup. Run 53193374668 built Swift application code but timed out type checking the old timeframe aggregation fixture. Simplified the fixture and corrected the redirect delegate parameter to URLRequest. Prefer arm64 with explicit Intel fallback for repeatable scroll comparison. Intel 53196500608 compiled and ran tests. XCTest failed to terminate the app across cases, including the persistence relaunch. Verified Welcome, Access, Research, Measurement and Deselected screenshots. Intel Markets scroll 2.731 s signpost, 9.910 s clock. No speedup established across hosts. Background before simulator termination, allow one recorded retry and accommodate Intel runner time. Intel 53201802160 passed welcome, session and 44 unit cases, with other UI timeouts. ARM 53210010716 passed assistant, chart, markets, drawing and scroll. Access screenshot showed the correct view but the asynchronous test timed out querying its heading. Markets drag and deceleration averaged 2.506 s, clock 6.116 s. No clear improvement. Run access first, with an inverted expectation throughout the hold and a slower drag for touch testing. Final results above.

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
