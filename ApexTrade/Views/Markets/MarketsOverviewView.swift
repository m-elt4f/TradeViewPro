import SwiftUI

struct MarketsOverviewView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var selectedSection: MarketSection = .overview
    @State private var selectedAssetClass: AssetClass = .crypto
    @State private var minChangeFilter: Double = -100
    let onSelectSymbol: (MarketSymbol) -> Void

    enum MarketSection: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case heatmap = "Heatmap"
        case screener = "Screener"
        case news = "News"
        case calendar = "Calendar"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(MarketSection.allCases) { sec in
                            Button {
                                selectedSection = sec
                            } label: {
                                Text(sec.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .liquidGlassPill(isActive: selectedSection == sec)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                }

                switch selectedSection {
                case .overview: overviewList
                case .heatmap: heatmapGrid
                case .screener: screenerView
                case .news: newsList
                case .calendar: calendarList
                }
            }
            .navigationTitle("Markets")
            .task { await env.refreshNewsAndCalendar() }
        }
    }

    private var overviewList: some View {
        List {
            ForEach(AssetClass.allCases) { cls in
                let symbols = SymbolCatalog.defaults.filter { $0.assetClass == cls }
                if !symbols.isEmpty {
                    Section(cls.rawValue) {
                        ForEach(symbols) { sym in
                            let q = env.quotes[sym.id]
                            Button { onSelectSymbol(sym) } label: {
                                HStack {
                                    Image(systemName: cls.symbolIcon).foregroundStyle(LiquidGlassTheme.accent)
                                    VStack(alignment: .leading) {
                                        Text(sym.ticker).font(.subheadline.weight(.semibold))
                                        Text(sym.displayName).font(.caption2).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if let q {
                                        VStack(alignment: .trailing) {
                                            Text(PriceFormatter.format(q.price, precision: sym.pricePrecision)).font(.caption.monospacedDigit().bold())
                                            Text(PriceFormatter.signedPercent(q.changePercent))
                                                .font(.caption2.monospacedDigit().bold())
                                                .foregroundStyle(q.isPositive ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                                        }
                                    } else {
                                        Text(sym.provider.requiresAPIKey ? "Key Req." : "Tap to load")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    private var heatmapGrid: some View {
        let items = SymbolCatalog.defaults.filter { env.quotes[$0.id] != nil }
        return ScrollView {
            if items.isEmpty {
                ContentUnavailableView(
                    "Load Watchlist Quotes First",
                    systemImage: "square.grid.2x2",
                    description: Text("Heatmap tiles display real percentage changes from fetched quotes—never fabricated prices.")
                )
                .padding(.top, 40)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(items) { sym in
                        if let q = env.quotes[sym.id] {
                            let isPos = q.isPositive
                            let intensity = min(0.85, max(0.22, abs(q.changePercent) / 8.0))
                            Button { onSelectSymbol(sym) } label: {
                                VStack(spacing: 4) {
                                    Text(sym.ticker).font(.caption.bold())
                                    Text(PriceFormatter.signedPercent(q.changePercent))
                                        .font(.caption2.monospacedDigit().weight(.semibold))
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 74)
                                .background((isPos ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish).opacity(intensity), in: RoundedRectangle(cornerRadius: 14))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
            }
        }
    }

    private var screenerView: some View {
        let matching = SymbolCatalog.defaults.filter { sym in
            guard sym.assetClass == selectedAssetClass else { return false }
            if let q = env.quotes[sym.id] { return q.changePercent >= minChangeFilter }
            return minChangeFilter <= -100
        }
        return VStack {
            VStack(spacing: 8) {
                Picker("Category", selection: $selectedAssetClass) {
                    ForEach(AssetClass.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.menu)
                HStack {
                    Text("Min 24h %: \(minChangeFilter <= -100 ? "Any" : PriceFormatter.signedPercent(minChangeFilter))")
                        .font(.caption)
                    Slider(value: $minChangeFilter, in: -10...10, step: 0.5)
                }
            }
            .padding(12)
            .liquidGlassCard(cornerRadius: 16)
            .padding(.horizontal, 14)

            List(matching) { sym in
                Button { onSelectSymbol(sym) } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(sym.ticker).font(.headline)
                            Text(sym.displayName).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if let q = env.quotes[sym.id] {
                            Text(PriceFormatter.signedPercent(q.changePercent))
                                .font(.caption.monospacedDigit().bold())
                                .foregroundStyle(q.isPositive ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .scrollContentBackground(.hidden)
        }
    }

    private var newsList: some View {
        Group {
            if env.newsArticles.isEmpty {
                ContentUnavailableView(
                    "Market News Unavailable",
                    systemImage: "newspaper",
                    description: Text("Add a free Finnhub API key in Settings → API Keys to load live market headlines.")
                )
            } else {
                List(env.newsArticles) { article in
                    if let url = URL(string: article.url) {
                        Link(destination: url) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(article.headline).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                Text(article.summary).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                HStack {
                                    Text(article.source).font(.caption2.bold())
                                    Spacer()
                                    Text(PriceFormatter.shortDateTime(article.publishedAt)).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
    }

    private var calendarList: some View {
        Group {
            if env.economicEvents.isEmpty {
                ContentUnavailableView(
                    "Economic Calendar Unavailable",
                    systemImage: "calendar.badge.clock",
                    description: Text("Add a free Finnhub API key in Settings → API Keys to load macro economic events.")
                )
            } else {
                List(env.economicEvents) { evt in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("\(evt.country) • \(evt.event)").font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(evt.impact.uppercased())
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.orange.opacity(0.2), in: Capsule())
                        }
                        HStack(spacing: 12) {
                            Text(PriceFormatter.shortDateTime(evt.time)).font(.caption2).foregroundStyle(.secondary)
                            if let est = evt.estimate { Text("Est: \(est)").font(.caption2) }
                            if let prev = evt.previous { Text("Prev: \(prev)").font(.caption2) }
                            if let act = evt.actual { Text("Act: \(act)").font(.caption2.bold()) }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
    }
}
