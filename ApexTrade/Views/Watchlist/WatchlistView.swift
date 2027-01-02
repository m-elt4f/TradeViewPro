import SwiftUI

struct WatchlistView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var showAddSymbol = false
    @State private var showNewWatchlist = false
    @State private var newWatchlistName = ""
    let onSelectSymbol: (MarketSymbol) -> Void

    private var currentWatchlist: Watchlist? {
        guard env.watchlists.indices.contains(env.activeWatchlistIndex) else { return nil }
        return env.watchlists[env.activeWatchlistIndex]
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                // Watchlist Selector Pills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing:Desk.gap) {
                        ForEach(env.watchlists.indices, id: \.self) { idx in
                            Button {
                                env.activeWatchlistIndex = idx
                            } label: {
                                Text(env.watchlists[idx].name)
                                    .filterPill(env.activeWatchlistIndex == idx)
                            }
                            .buttonStyle(.plain)
                        }
                        Button { showNewWatchlist = true } label: {
                            Image(systemName: "plus")
                                .font(Desk.badge)
                                .frame(width:Desk.target,height:Desk.target)
                                .background(Color.primary.opacity(0.06),in:Circle())
                                .accessibilityLabel("New watchlist")
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal,Desk.inset)
                }

                List {
                    if !env.recentSymbolIDs.isEmpty {
                        Section("Recent Symbols") {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing:Desk.gap) {
                                    ForEach(env.recentSymbolIDs, id: \.self) { id in
                                        if let sym = SymbolCatalog.symbol(forID: id) {
                                            Button(sym.ticker) { onSelectSymbol(sym) }
                                                .font(Desk.badge)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .liquidGlassPill()
                                        }
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                            .listRowBackground(Color.clear)
                        }
                    }

                    if let wl = currentWatchlist {
                        Section(wl.name) {
                            ForEach(wl.symbolIDs, id: \.self) { symID in
                                if let sym = SymbolCatalog.symbol(forID: symID) {
                                    WatchLine(sym:sym,onSelectSymbol:onSelectSymbol)
                                }
                            }
                            .onDelete { offsets in
                                env.watchlists[env.activeWatchlistIndex].symbolIDs.remove(atOffsets: offsets)
                                env.persistWatchlists()
                            }
                            .onMove { src, dst in
                                env.watchlists[env.activeWatchlistIndex].symbolIDs.move(fromOffsets: src, toOffset: dst)
                                env.persistWatchlists()
                            }
                        }
                    }
                }.scrollContentBackground(.hidden).fontDesign(.rounded)
                .refreshable { await env.refreshWatchlistQuotes() }
            }
            .deskSurface().deskTitle("Watchlist")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAddSymbol = true } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showAddSymbol) {
                NavigationStack {
                    SymbolSearchSheetContent { sym in
                        guard env.watchlists.indices.contains(env.activeWatchlistIndex) else { return }
                        if !env.watchlists[env.activeWatchlistIndex].symbolIDs.contains(sym.id) {
                            env.watchlists[env.activeWatchlistIndex].symbolIDs.append(sym.id)
                            env.persistWatchlists()
                        }
                    }
                }
            }
            .alert("New Watchlist", isPresented: $showNewWatchlist) {
                TextField("List name", text: $newWatchlistName)
                Button("Create") {
                    let trimmed = newWatchlistName.trimmingCharacters(in: .whitespaces)
                    guard !trimmed.isEmpty else { return }
                    env.watchlists.append(Watchlist(name: trimmed, symbolIDs: []))
                    env.activeWatchlistIndex = env.watchlists.count - 1
                    env.persistWatchlists()
                    newWatchlistName = ""
                }
                Button("Cancel", role: .cancel) {}
            }
            .task(id:currentWatchlist?.symbolIDs) { await env.refreshWatchlistQuotes() }
        }
    }
}

private struct WatchLine: View {
    @Environment(AppEnvironment.self) private var env
    let sym: MarketSymbol
    let onSelectSymbol: (MarketSymbol) -> Void
    var body: some View {
        let quote = env.rowQuote(sym)
        Button { onSelectSymbol(env.displaySymbol(sym)) } label: {
            HStack {
                MarketIcon(symbol:sym)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(sym.ticker).font(Desk.heading)
                        if let q = quote {
                            Text(q.freshness == .realTime ? q.timestamp.formatted(date:.omitted,time:.shortened) : q.freshness.badgeText)
                                .font(Desk.badge)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background((q.freshness == .realTime ? LiquidGlassTheme.bullish : LiquidGlassTheme.warning).opacity(0.2), in: Capsule())
                                .foregroundStyle(q.freshness == .realTime ? LiquidGlassTheme.bullish : LiquidGlassTheme.warning)
                        }
                    }
                    Text(quote.map { $0.sourceLabel } ?? sym.displayName)
                         .font(Desk.caption)
                        .foregroundStyle(.secondary)
                    if let q = quote, !sym.sampled, !sym.daily, q.high > 0 {
                        Text("H \(PriceFormatter.format(q.high, precision: sym.pricePrecision))  L \(PriceFormatter.format(q.low, precision: sym.pricePrecision))  Vol \(PriceFormatter.compactVolume(q.volume))")
                             .font(Desk.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(quote.map { PriceFormatter.format($0.price, precision: sym.pricePrecision) } ?? env.quotePlaceholder(sym))
                         .font(Desk.secondary.monospacedDigit().weight(.bold))
                    if let q = quote {
                        Text(q.previousClose > 0 ? PriceFormatter.signedPercent(q.changePercent):"—")
                             .font(Desk.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(q.isPositive ? LiquidGlassTheme.bullish : LiquidGlassTheme.bearish)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }
}
