import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var twelveDataKey = ""
    @State private var finnhubKey = ""
    @State private var polygonKey = ""
    @State private var saveBanner: String?
    @State private var cacheSizeText = "0 KB"

    var body: some View {
        Form {
            Section("Appearance") {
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
                SecureField("Polygon.io API Key (Optional)", text: $polygonKey)
                Button("Save Keys to Keychain") {
                    _ = KeychainStore.save(twelveDataKey, for: .twelveData)
                    _ = KeychainStore.save(finnhubKey, for: .finnhub)
                    _ = KeychainStore.save(polygonKey, for: .polygon)
                    saveBanner = "Keys saved securely on this device."
                }
                if let saveBanner {
                    Text(saveBanner).font(.caption).foregroundStyle(LiquidGlassTheme.bullish)
                }
                Text("Crypto pairs (Binance & Coinbase) work with zero API keys. Twelve Data and Finnhub offer free personal tiers.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Section("Local Storage & Cache") {
                LabeledContent("Cached Market Data", value: cacheSizeText)
                Button("Clear Market Data Cache", role: .destructive) {
                    Task {
                        await LocalStore.shared.clearCache()
                        await updateCacheSize()
                    }
                }
                Button("Reset Paper Trading Account ($100,000)", role: .destructive) {
                    env.paperEngine = PaperTradingEngine(account: PaperAccount())
                    Task { await env.persistPaperState() }
                }
            }

            Section("About ApexTrade") {
                LabeledContent("Privacy", value: "Local-only • Zero ads • Zero telemetry")
                LabeledContent("Real-money execution", value: "Disabled (Paper Only)")
            }
        }
        .navigationTitle("Settings")
        .task {
            twelveDataKey = KeychainStore.read(key: .twelveData) ?? ""
            finnhubKey = KeychainStore.read(key: .finnhub) ?? ""
            polygonKey = KeychainStore.read(key: .polygon) ?? ""
            await updateCacheSize()
        }
    }

    private func updateCacheSize() async {
        let bytes = await LocalStore.shared.cacheSizeBytes()
        cacheSizeText = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
