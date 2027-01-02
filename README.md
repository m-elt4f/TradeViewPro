# Trade World

Native iPhone market analysis and paper trading. SwiftUI Canvas draws charts directly from local candle and trade data. Beta 5 requires an online invitation. There is no brokerage integration, advertising or paid AI service.

- [Build and signing](docs/INSTALLATION.md)
- [Provider coverage and sample boundaries](docs/API_KEYS_AND_LICENSING.md)
- [Features and limitations](docs/FEATURES.md)
- [Engineering handoff and verification](PROGRESS.md)
- [Actions](https://github.com/m-elt4f/TradeViewPro/actions) · [Releases](https://github.com/m-elt4f/TradeViewPro/releases)

## Beta 5 · invite service live

[Unsigned Beta 5 IPA](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.5/TradeWorld-v1.0-Beta5.ipa) · [SHA-256](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.5/SHA256SUMS.txt) · [51 passing simulator tests](https://github.com/m-elt4f/TradeViewPro/actions/runs/53213482575)

The welcome waits for Continue. The [access service](docs/ACCESS.md) is deployed. Activation requires a valid invitation and an internet connection. Production activation and session validation have been verified over HTTPS. Trade World AI runs bilingual chart analysis on device. Tap the globe on Charts to analyze the current market, enter a symbol or read labels from Photos. Drag the globe to either edge. Tap a range to show its measurements and tap empty space to hide them.

## Verified Beta 4

[Download Trade World 1.0 Beta 4 for iPhone](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.4/TradeWorld-v1.0-Beta4.ipa) · [Checksum](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.4/SHA256SUMS.txt) · [Build and tests](https://github.com/m-elt4f/TradeViewPro/actions/runs/53138165837)

The arm64 device build is unsigned. It requires [Apple signing and provisioning](docs/INSTALLATION.md) to install. Xcode 26.6 passed 40 unit/integration tests and five UI tests on the iPhone 17 Pro Max simulator. The owner confirmed the Beta 1 installation on a physical iPhone. Physical device performance and in-place upgrade testing for Beta 4 remain open.

Crypto prices load automatically from Coinbase and Kraken. USD and USDT remain separate. The chart identifies the source and supports 13 intervals. Public feeds need no keys. Coverage and history depend on venue availability. See [market data and provenance](docs/API_KEYS_AND_LICENSING.md) for limits and the live test scripts.

Beta 4 adds the layered welcome, chart news, exchange status, a US economic calendar, optional online Dari translation and twelve forecasting and measurement tools. Tap the bolt for symbol mentions and the clock for session coverage. See [sources, privacy and limits](docs/API_KEYS_AND_LICENSING.md).

## First session

1. Open Charts. The initial instrument is Coinbase BTC-USD. Tap its name to change the venue or pair. Long press it to add the pair to Favorites.
2. Drag to scroll, pinch to zoom, drag the right axis to change price scale, hold to inspect OHLC, time and price, then tap to dismiss. Double tap resets the viewport. Swipe the bottom toolbar horizontally for more tools.
3. Chart controls group intervals, load history, replay bars and export source OHLCV. Tap Draw, pick a tool and tap each anchor. For positions, use entry, stop, then target. Tap an object on the chart to edit its handles or drag the object to move it. Star frequently used tools in Draw for quick access in portrait.
4. Signals explains pattern criteria. Flow shows candle estimates separately from observed trades and depth. Markets → Screener runs a scan. Tools → Strategy lab tests a long/cash rule against the loaded market. Trade uses virtual funds only.
5. Tools → Settings exports or imports a private library. Keep shared JSON private. Optional provider keys remain on the device.

The repository is public. Keep credentials out of commits, issue reports, screenshots and release artifacts. The Expo files under Legacy preserve the previous repository and are outside the Xcode build.
