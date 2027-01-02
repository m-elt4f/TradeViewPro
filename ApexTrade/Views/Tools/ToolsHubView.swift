import SwiftUI

struct ToolsHubView: View {
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        NavigationStack {
            List {
                Section("Alerts & Analysis") {
                    NavigationLink { StrategyLab() } label: { Label("Strategy lab",systemImage:"chart.line.uptrend.xyaxis") }
                    NavigationLink {
                        AlertsView()
                    } label: {
                        Label("Price & Indicator Alerts (\(env.alertRules.count))", systemImage: "bell.badge.fill")
                    }
                    NavigationLink {
                        RiskCalculatorView()
                    } label: {
                        Label("Position Size & Risk Calculator", systemImage: "function")
                    }
                }

                Section("Journal & Layouts") {
                    NavigationLink {
                        TradingJournalView()
                    } label: {
                        Label("Trading Journal (\(env.journalEntries.count))", systemImage: "book.closed.fill")
                    }
                    NavigationLink {
                        SavedLayoutsListView()
                    } label: {
                        Label("Saved Chart Layouts (\(env.savedLayouts.count))", systemImage: "rectangle.grid.2x2.fill")
                    }
                }

                Section("Preferences") {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label("Settings & API Keys", systemImage: "gearshape.fill")
                    }
                }
            }.deskList().symbolRenderingMode(.hierarchical).imageScale(.medium).tint(LiquidGlassTheme.actionInk)
            .navigationTitle("Tools")
        }
    }
}

private struct SavedLayoutsListView: View {
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        List {
            if env.savedLayouts.isEmpty {
                ContentUnavailableView("No Saved Layouts", systemImage: "rectangle.grid.2x2", description: Text("Save a layout from the Chart toolbar to quickly restore it."))
            } else {
                ForEach(env.savedLayouts) { layout in
                    Button {
                        Task { await env.restore(layout) }
                    } label: {
                        VStack(alignment: .leading) {
                            Text(layout.name).font(.headline)
                            Text("\(layout.layoutMode.rawValue) • \(layout.isSynchronized ? "Synchronized" : "Independent")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { offsets in
                    env.savedLayouts.remove(atOffsets: offsets)
                    env.persistLayouts()
                }
            }
        }.deskList()
        .navigationTitle("Saved Layouts")
    }
}
