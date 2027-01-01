# Trade World

Native iPhone market analysis and paper trading. SwiftUI Canvas draws charts directly from local candle and trade data. The app has no brokerage integration, backend, advertising, telemetry or mandatory login.

- [Build and signing](docs/INSTALLATION.md)
- [Provider coverage and sample boundaries](docs/API_KEYS_AND_LICENSING.md)
- [Features and limitations](docs/FEATURES.md)
- [Engineering handoff and verification](PROGRESS.md)
- [Actions](https://github.com/m-elt4f/TradeViewPro/actions) · [Releases](https://github.com/m-elt4f/TradeViewPro/releases)

## Verified beta

[Download ApexTrade 1.0 Beta 2 for iPhone](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.2/ApexTrade-v1.0-Beta2.ipa) · [Checksum](https://github.com/m-elt4f/TradeViewPro/releases/download/v1.0.0-beta.2/SHA256SUMS.txt) · [Build and tests](https://github.com/m-elt4f/TradeViewPro/actions/runs/53079255981)

The arm64 device build is unsigned. It requires [Apple signing and provisioning](docs/INSTALLATION.md) to install. Xcode 26.6 passed 30 unit tests and two UI tests on the iPhone 17 Pro Max simulator. The owner confirmed the Beta 1 installation on a physical iPhone. Device testing of Beta 2 remains open.

Crypto prices load automatically from Coinbase and Kraken. USD and USDT remain separate. The chart identifies the source and supports 13 intervals. Public feeds need no keys. Coverage and history depend on venue availability. See [market data and provenance](docs/API_KEYS_AND_LICENSING.md) for limits and the live test scripts.

## First session

1. Open Charts. The initial instrument is Coinbase BTC-USD. Tap its name to change the venue or pair. Long press it to add the pair to Favorites.
2. Drag to scroll, pinch to zoom, drag the right axis to change price scale, hold to inspect OHLC, time and price, then tap to dismiss. Double tap resets the viewport. Swipe the bottom toolbar horizontally for more tools.
3. Chart controls group intervals, load history, replay bars and export source OHLCV. Tap Draw, pick a tool and tap each anchor. For positions, use entry, stop, then target. Tap an object on the chart to edit its handles or drag the object to move it. Star frequently used tools in Draw for quick access in portrait.
4. Signals explains pattern criteria. Flow shows candle estimates separately from observed trades and depth. Markets → Screener runs a scan. Tools → Strategy lab tests a long/cash rule against the loaded market. Trade uses virtual funds only.
5. Tools → Settings exports or imports a private library. Keep shared JSON private. Optional provider keys remain on the device.

The repository is public. Keep credentials out of commits, issue reports, screenshots and release artifacts. The Expo files under Legacy preserve the previous repository and are outside the Xcode build.
