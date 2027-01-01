# ApexTrade

Native iPhone market analysis and paper trading. SwiftUI Canvas draws charts directly from local candle and trade data. The app has no brokerage integration, backend, advertising, telemetry or mandatory login.

- [Build and signing](docs/INSTALLATION.md)
- [Provider coverage and sample boundaries](docs/API_KEYS_AND_LICENSING.md)
- [Features and limitations](docs/FEATURES.md)
- [Engineering handoff and verification](PROGRESS.md)
- [Actions](https://github.com/m-elt4f/TradeViewPro/actions) · [Releases](https://github.com/m-elt4f/TradeViewPro/releases)

## First session

1. Open Charts. The initial instrument is Coinbase BTC-USD. Tap its name to change the venue or pair. Long press it to add the pair to Favorites.
2. Drag to scroll, pinch to zoom, drag the right axis to change price scale, tap to inspect and tap again to pan. Double tap resets the viewport. Swipe the bottom toolbar horizontally for more tools.
3. Chart controls group intervals, load history, replay bars and export source OHLCV. Tap Draw, pick a tool and tap each anchor. For positions, use entry, stop, then target. Select an existing drawing in Draw to move its handles.
4. Signals explains pattern criteria. Flow shows candle estimates separately from observed trades and depth. Markets → Screener runs a scan. Tools → Strategy lab tests a long/cash rule against the loaded market. Trade uses virtual funds only.
5. Tools → Settings exports or imports a private library. Keep shared JSON private. Optional provider keys remain on the device.

The repository is public. Keep credentials out of commits, issue reports, screenshots and release artifacts. The Expo files under Legacy preserve the previous repository and are outside the Xcode build.
