import SwiftUI

struct ContentView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedTab: Tab = .charts

    enum Tab: Hashable {
        case charts, watchlist, markets, trade, tools
    }

    var body: some View {
        ZStack {
            LiquidGlassTheme.ambientGradient(for: colorScheme)
                .ignoresSafeArea()

            TabView(selection: $selectedTab) {
                ChartScreenView()
                    .tabItem { Label("Charts", systemImage: "chart.xyaxis.line") }
                    .tag(Tab.charts)

                WatchlistView(onSelectSymbol: { symbol in
                    selectedTab = .charts
                    Task { await env.loadChart(symbol: symbol, timeframe: env.timeframe) }
                })
                .tabItem { Label("Watchlist", systemImage: "list.star") }
                .tag(Tab.watchlist)

                MarketsOverviewView(onSelectSymbol: { symbol in
                    selectedTab = .charts
                    Task { await env.loadChart(symbol: symbol, timeframe: env.timeframe) }
                })
                .tabItem { Label("Markets", systemImage: "globe.americas.fill") }
                .tag(Tab.markets)

                PaperTradingView()
                    .tabItem { Label("Trade", systemImage: "arrow.left.arrow.right.circle.fill") }
                    .tag(Tab.trade)

                ToolsHubView()
                    .tabItem { Label("Tools", systemImage: "slider.horizontal.3") }
                    .tag(Tab.tools)
            }
            .tint(LiquidGlassTheme.actionInk)
        }
    }
}
