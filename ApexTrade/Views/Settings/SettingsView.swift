import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var twelveDataKey = ""
    @State private var finnhubKey = ""
    @State private var reset = false
    @State private var saveBanner: String?
    @State private var cacheSizeText = "0 KB"

    @State private var welcome = false
    var body: some View {
        Form {
            Section("Appearance") {
                Button("Replay welcome",systemImage:"play.circle") { welcome = true }
                    .fullScreenCover(isPresented:$welcome) { Welcome { welcome = false } }
                Picker("Theme", selection: Binding(
                    get: { env.preferredScheme },
                    set: {
                        env.preferredScheme = $0
                        env.persistTheme()
                    }
                )) {
                    Text("System").tag("system")
                    Text("Liquid Dark").tag("dark")
                    Text("Liquid Light").tag("light")
                }
                .pickerStyle(.segmented)
            }

            Section("API Keys (Stored in iOS Keychain)") {
                SecureField("Twelve Data API Key (Stocks/FX/ETFs)", text: $twelveDataKey)
                SecureField("Finnhub API Key (News/Calendar)", text: $finnhubKey)
                Button("Save Keys to Keychain") {
                    let stock = KeychainStore.save(twelveDataKey, for: .twelveData)
                    let news = KeychainStore.save(finnhubKey, for: .finnhub)
                    env.hasStockKey = APIConfiguration.hasTwelveDataKey
                    saveBanner = stock && news ? "Keychain updated." : "Could not save one or more keys."
                }
                if let saveBanner {
                    Text(saveBanner).font(.caption).foregroundStyle(LiquidGlassTheme.bullish)
                }
                Text("Coinbase and Kraken public crypto feeds need no keys. Use only permitted free data. Other coverage varies by entitlement.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            LibraryTransfer()
            Section("Local Storage & Cache") {
                LabeledContent("Cached Market Data", value: cacheSizeText)
                Button("Clear Market Data Cache", role: .destructive) {
                    Task {
                        await LocalStore.shared.clearCache()
                        await updateCacheSize()
                    }
                }
                Button("Reset Paper Trading Account ($100,000)", role: .destructive) {
                    reset = true
                }.confirmationDialog("Erase virtual positions, orders and history?",isPresented:$reset,titleVisibility:.visible) {
                    Button("Reset paper account",role:.destructive) {
                        env.paperEngine = PaperTradingEngine(account:PaperAccount())
                        Task { await env.persistPaperState() }
                    }
                }
            }

            Section("About Trade World") {
                LabeledContent("Version", value: "1.0 Beta 5")
                LabeledContent("Privacy", value: "Local storage • Optional online translation")
                LabeledContent("Real-money execution", value: "Disabled (Paper Only)")
            }
        }
        .navigationTitle("Settings")
        .task {
            twelveDataKey = KeychainStore.read(key: .twelveData) ?? ""
            finnhubKey = KeychainStore.read(key: .finnhub) ?? ""
            await updateCacheSize()
        }
    }

    private func updateCacheSize() async {
        let bytes = await LocalStore.shared.cacheSizeBytes()
        cacheSizeText = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
