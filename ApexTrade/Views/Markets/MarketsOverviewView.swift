import SwiftUI

struct MarketsOverviewView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var selectedSection: MarketSection = .overview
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
                                    .font(.subheadline.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .filterPill(selectedSection == sec)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                }

                switch selectedSection {
                case .overview: overviewList
                case .heatmap: heatmapGrid
                case .screener: TechnicalScan(onSelect:onSelectSymbol)
                case .news: NewsDesk(symbol:env.selectedSymbol,calendar:false)
                case .calendar: NewsDesk(symbol:env.selectedSymbol,calendar:true)
                }
            }
            .deskSurface().navigationTitle("Markets")
        }
    }

    private static let groups = Dictionary(grouping:SymbolCatalog.defaults,by: \.assetClass)
    private var overviewList: some View {
        List {
            ForEach(AssetClass.allCases) { cls in
                let symbols = Self.groups[cls] ?? []
                if !symbols.isEmpty {
                    Section(cls.rawValue) {
                        ForEach(symbols) { sym in
                            MarketLine(sym:sym,onSelectSymbol:onSelectSymbol)
                        }
                    }
                }
            }
        }.scrollContentBackground(.hidden).fontDesign(.rounded).listSectionSpacing(18)
    }

    private var heatmapGrid: some View {
        let items = SymbolCatalog.defaults.filter { (env.displayQuote($0)?.previousClose ?? 0) > 0 }
        return ScrollView {
            if items.isEmpty {
                ContentUnavailableView(
                    "Waiting for market prices",
                    systemImage: "square.grid.2x2",
                    description: Text("Prices refresh automatically when a provider is available.")
                )
                .padding(.top, 40)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum:116))], spacing: 10) {
                    ForEach(items) { sym in
                        if let q = env.rowQuote(sym) {
                            let isPos = q.isPositive
                            let intensity = min(0.50, max(0.14, abs(q.changePercent) / 8.0))
                            Button { onSelectSymbol(env.displaySymbol(sym)) } label: {
                                VStack(spacing: 4) {
                                    MarketIcon(symbol:sym,size:20)
                                    Text(sym.ticker).font(.caption.bold())
                                    Text(q.sourceLabel).font(.caption2).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                                    Text(q.previousClose > 0 ? PriceFormatter.signedPercent(q.changePercent):"—")
                                        .font(.caption2.monospacedDigit().weight(.semibold))
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 94)
                                .overlay(RoundedRectangle(cornerRadius:16).strokeBorder((isPos ? LiquidGlassTheme.bullish:LiquidGlassTheme.bearish).opacity(intensity)))
                                .background((isPos ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish).opacity(intensity), in: RoundedRectangle(cornerRadius: 16))
                                .background(Color(hex:"#10151D"),in:RoundedRectangle(cornerRadius:16))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
            }
        }
    }

}

private struct MarketLine: View {
    @Environment(AppEnvironment.self) private var env
    let sym: MarketSymbol
    let onSelectSymbol: (MarketSymbol) -> Void
    var body: some View {
        let q = env.rowQuote(sym)
        Button { onSelectSymbol(env.displaySymbol(sym)) } label: {
            HStack {
                MarketIcon(symbol:sym)
                VStack(alignment: .leading) {
                    Text(sym.ticker).font(.body.weight(.semibold))
                    Text(q?.sourceLabel ?? sym.displayName).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                if let q {
                    VStack(alignment: .trailing) {
                        Text(PriceFormatter.format(q.price, precision: sym.pricePrecision)).font(.subheadline.monospacedDigit().bold())
                        Text(q.previousClose > 0 ? PriceFormatter.signedPercent(q.changePercent):"—")
                            .font(.caption2.monospacedDigit().bold())
                            .foregroundStyle(q.isPositive ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                    }
                } else {
                    Text(env.quotePlaceholder(sym))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .buttonStyle(.plain)
        .task(id:sym.id) {
            guard sym.provider == .twelveData, env.hasStockKey, q == nil else { return }
            try? await Task.sleep(for:.milliseconds(650))
            guard !Task.isCancelled else { return }
            if let value = try? await MarketDataManager.shared.fetchQuote(symbol:sym) { env.quotes[sym.id] = value }
        }
        .accessibilityIdentifier((q == nil ? "pending." : "quote.") + sym.ticker)
    }
}
