import SwiftUI

/// Multi-chart grid supporting 2-vertical, 2-horizontal, and 4-chart synchronized layouts.
struct MultiChartLayoutView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.colorScheme) private var colorScheme
    let mode: MultiChartLayoutMode

    var body: some View {
        let panes = Array(0..<mode.paneCount)
        switch mode {
        case .single:
            singlePane(index: 0)
        case .splitVertical:
            HStack(spacing: 4) {
                ForEach(panes, id: \.self) { idx in singlePane(index: idx) }
            }
            .padding(4)
        case .splitHorizontal:
            VStack(spacing: 4) {
                ForEach(panes, id: \.self) { idx in singlePane(index: idx) }
            }
            .padding(4)
        case .quad:
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow {
                    singlePane(index: 0)
                    singlePane(index: 1)
                }
                GridRow {
                    singlePane(index: 2)
                    singlePane(index: 3)
                }
            }
            .padding(4)
        }
    }

    private func paneTimeframe(for index: Int) -> Timeframe {
        if env.isSynchronized { return env.timeframe }
        let defaults: [Timeframe] = [.m15, .h1, .h4, .d1]
        return defaults[index % defaults.count]
    }

    private func singlePane(index: Int) -> some View {
        let tf = paneTimeframe(for: index)
        return VStack(spacing: 0) {
            HStack {
                Text("\(env.selectedSymbol.ticker) • \(tf.rawValue)")
                    .font(.system(size: 10, weight: .bold))
                Spacer()
                if env.isSynchronized {
                    Image(systemName: "link")
                        .font(.system(size: 9))
                        .foregroundStyle(LiquidGlassTheme.accent)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)

            ChartWebView(
                candles: env.candles,
                indicators: index == 0 ? env.indicatorOutputs : [],
                chartType: env.chartType,
                precision: env.selectedSymbol.pricePrecision,
                livePriceTick: env.livePriceTick,
                isDarkMode: colorScheme == .dark
            )
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
