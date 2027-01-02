# Trade World

Native iPhone market analysis and paper trading. SwiftUI Canvas draws charts directly from local candle and trade data. Beta 11 requires an online invitation. There is no brokerage integration, advertising or paid AI service.

- [Build and signing](docs/INSTALLATION.md)
- [Provider coverage and sample boundaries](docs/API_KEYS_AND_LICENSING.md)
- [Features and limitations](docs/FEATURES.md)
- [Engineering handoff and verification](PROGRESS.md)
- [Actions](https://github.com/m-elt4f/TradeViewPro/actions) · [Releases](https://github.com/m-elt4f/TradeViewPro/releases)

## Trade World 1.0 Beta 11

[Download the unsigned IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.11/TradeWorld-v1.0-Beta11.ipa) · [SHA-256](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.11/SHA256SUMS.txt) · [85 simulator tests passed](https://github.com/m-elt4f/TradeViewPro/actions/runs/53340439434)

One-tap ranges include both wicks. Choose Body in Drawings → Style to measure open to close. Position shading stays behind candles after deselection. Screen titles and comparable controls now share compact native sizing.

[Visual evidence](docs/FEATURES.md#beta-11) · [Measurements](PROGRESS.md#beta-11). Simulator gesture automation took 7.51 s versus 8.59 s in Beta 10. The dense benchmark rose from 24 to 27 ms. No physical-device measurements.

## Previous · Trade World 1.0 Beta 10

[Download the unsigned IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.10/TradeWorld-v1.0-Beta10.ipa) · [SHA-256](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.10/SHA256SUMS.txt) · [83 passing iPhone 17 Pro Max simulator tests](https://github.com/m-elt4f/TradeViewPro/actions/runs/53306513741)

Tap a candle to measure its body, or select Full Candle in Drawings → Style. Choose R:R on a position drawing to fix one leg and adjust the other. Ask Baymax a follow-up in English or Dari about levels, momentum or invalidation.

The 20-step dense overlay calculation averaged 24 ms against 61 ms on the repeated Beta 9 baseline. Simulator callback gaps remain. Physical-device performance has not been measured. See [measurements and limitations](PROGRESS.md#beta-10).

## Previous · Trade World 1.0 Beta 9

[Download the unsigned IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.9/TradeWorld-v1.0-Beta9.ipa) · [SHA-256](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.9/SHA256SUMS.txt) · [75 passing simulator tests](https://github.com/m-elt4f/TradeViewPro/actions/runs/53274987493)

Tap the chart waveform to compare closed candles across intervals. Select a long or short drawing and tap % to explore demo sizing. Open Replay practice under More to trade a historical sample in a separate temporary ledger.

## Previous · Trade World 1.0 Beta 8

[Download the unsigned IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.8/TradeWorld-v1.0-Beta8.ipa) · [SHA-256](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.8/SHA256SUMS.txt) · [67 passing simulator tests](https://github.com/m-elt4f/TradeViewPro/actions/runs/53259403275)

The chart robot blinks and rests after five seconds. Tap it for bilingual chart chat. Indicator parameters now have individual controls. Both demo accounts use matching balance cards and confirmation dialogs. The new welcome appears on first install only.

## Previous · Trade World 1.0 Beta 7

[Download the unsigned IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.7/TradeWorld-v1.0-Beta7.ipa) · [SHA-256](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.7/SHA256SUMS.txt) · [65 passing simulator tests](https://github.com/m-elt4f/TradeViewPro/actions/runs/53251970103)

Use Indicators to reorder and persist studies or try Custom Indicator for chart-only rule scripts. Hold a selected drawing handle for the loupe. The white robot opens bilingual on-device Trade World AI. Recent authorizations restore during online validation. Open Trade for Spot or Futures simulations. Beta 6 paper balances and positions remain in Futures.

Kraken spot FX, sampled gold and silver, Canadian currency indices and government yields are available without a market data key. Benchmark, energy, ETF and equity listings can be unavailable. See [data limits](docs/API_KEYS_AND_LICENSING.md) and [test evidence](PROGRESS.md).

## Previous · Trade World 1.0 Beta 6

[Unsigned Beta 6 IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.6/TradeWorld-v1.0-Beta6.ipa) · [SHA-256](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.6/SHA256SUMS.txt) · [57 passing simulator tests](https://github.com/m-elt4f/TradeViewPro/actions/runs/53239955635)

New users tap Continue and activate online. Returning users see a neutral screen while the existing [access service](docs/ACCESS.md) verifies their session. Charts remembers the last market and interval. Drag the AI button anywhere within Charts or tap it for bilingual analysis, follow-ups and local screenshot recognition. See [release verification and device limitations](PROGRESS.md).

## Verified Beta 4

[Download Trade World 1.0 Beta 4 for iPhone](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.4/TradeWorld-v1.0-Beta4.ipa) · [Checksum](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.4/SHA256SUMS.txt) · [Build and tests](https://github.com/m-elt4f/TradeViewPro/actions/runs/53138165837)

The arm64 device build is unsigned. It requires [Apple signing and provisioning](docs/INSTALLATION.md) to install. Xcode 26.6 passed 40 unit/integration tests and five UI tests on the iPhone 17 Pro Max simulator. The owner confirmed the Beta 1 installation on a physical iPhone. Physical device performance and in-place upgrade testing for Beta 4 remain open.

Crypto prices load automatically from Coinbase and Kraken. USD and USDT remain separate. The chart identifies the source and supports 13 intervals. Public feeds need no keys. Coverage and history depend on venue availability. See [market data and provenance](docs/API_KEYS_AND_LICENSING.md) for limits and the live test scripts.

Beta 4 adds the layered welcome, chart news, exchange status, a US economic calendar, optional online Dari translation and twelve forecasting and measurement tools. Tap the bolt for symbol mentions and the clock for session coverage. See [sources, privacy and limits](docs/API_KEYS_AND_LICENSING.md).

## First session

1. Open Charts. The initial instrument is Coinbase BTC-USD. Tap its name to change the venue or pair. Long press it to add the pair to Favorites.
2. Drag to scroll, pinch to zoom, drag the right axis to change price scale, hold to inspect OHLC, time and price, then tap to dismiss. Double tap resets the viewport. Tap the interval for the timeframe grid or More for grouped tools.
3. Chart controls load history, replay bars and export source OHLCV. Tap Draw, pick a tool and tap each anchor. For positions, use entry, stop, then target. Tap an object on the chart to edit its handles or drag the object to move it. Star frequently used tools in Draw for quick access in portrait.
4. Signals explains pattern criteria. Flow shows candle estimates separately from observed trades and depth. Markets → Screener runs a scan. Tools → Strategy lab tests a long/cash rule against the loaded market. Trade uses virtual funds only.
5. Tools → Settings exports or imports a private library. Keep shared JSON private. Optional provider keys remain on the device.

The repository is public. Keep credentials out of commits, issue reports, screenshots and release artifacts. The Expo files under Legacy preserve the previous repository and are outside the Xcode build.
