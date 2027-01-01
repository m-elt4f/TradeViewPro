# Market data and provenance

ApexTrade requests public crypto data directly from the selected venue. A symbol ID includes the provider, exchange and ticker. USD and USDT books are separate. There is no cross-venue fallback. Missing intervals are left empty. No data is scraped. Observe local availability, exchange terms and personal-use restrictions. A public API does not grant redistribution rights.

| Venue | Source and behavior |
| --- | --- |
| Coinbase Exchange | [Candles](https://docs.cdp.coinbase.com/exchange/reference/exchangerestapi_getproductcandles), stats and ticker on api.exchange.coinbase.com. Backfill requests cover up to 300 time buckets. The default response can vary in size. [Matches and level2_batch](https://docs.cdp.coinbase.com/exchange/websocket-feed/channels) on ws-feed.exchange.coinbase.com. A match reports maker side, so the app inverts it to derive aggressor direction. |
| Kraken | [OHLC](https://docs.kraken.com/api/docs/rest-api/get-ohlc-data/), ticker and depth on api.kraken.com. Limited recent history, including a still-open bar. [WebSocket v2 trades](https://docs.kraken.com/api/docs/websocket-v2/trade/) report taker side. Depth uses five-second REST snapshots while viewed. |
| Binance | [Klines and 24-hour ticker](https://developers.binance.com/docs/binance-spot-api-docs/rest-api/market-data-endpoints), [trade and partial depth streams](https://developers.binance.com/docs/binance-spot-api-docs/web-socket-streams) where permitted. Buyer-maker means the seller was aggressive. One-second source bars are enabled only on this venue. |
| Twelve Data | Optional [time series and quotes](https://twelvedata.com/docs) using a personal key. Marked delayed. Instrument coverage, exchange permissions and quotas vary. Unavailable instruments show an error. Missing volume is encoded as zero and should be treated as unknown. |
| Finnhub | Optional [news and calendar](https://finnhub.io/docs/api) using a personal key. An endpoint outside the account entitlement may return no entries. |

Crypto requires no keys. For optional data use only an existing permitted free tier. Enter a key in Tools → Settings. Keychain entries are device-only. Leave the build-time variables blank and never embed credentials in an IPA. No paid service has been configured.

The HTTP client paces each host and observes HTTP 429/418 cooldowns. History loads a recent window first. Request more through chart controls. Backfill stops at the first exhausted page, cancellation, an error, or 40,000 stored chart bars. The effective history depends on granularity, listing age, venue limits and gaps. Smaller intervals aggregate to UTC buckets. A partial edge bucket is possible. Cache files live in the iOS caches directory and can be evicted.

REST means a fetched snapshot. LIVE on the primary price chart requires a recently observed print. STALE means no print within the last minute. CACHED is an offline fallback. The watchlist shows quote timestamps. A timestamp can be the fetch time if the venue lacks a trade timestamp. Displayed change uses the provider's reference price, which may be a session open, rolling open or previous close.

Price-bin profiles approximate volume by spreading each bar across touched bins. TPO counts bars touching each bin. Trade footprint and cumulative volume delta use only observed prints from the current bounded window. Dropped messages, subscription changes, backgrounding and reconnects can leave gaps. Depth represents resting orders. No inferred aggressor volume is shown as exchange-reported flow.
