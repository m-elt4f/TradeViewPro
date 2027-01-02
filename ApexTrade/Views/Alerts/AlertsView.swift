import SwiftUI

struct AlertsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var showCreateAlert = false
    @State private var condition: AlertConditionType = .priceAbove
    @State private var thresholdText = ""
    @State private var selectedIndicator: IndicatorType = .rsi
    @State private var customConditionText = "RSI < 30 AND PRICE > 50000"
    @State private var watchlist = false
    @State private var message = ""
    @State private var repeatAlert = false

    private var canSave: Bool {
        if watchlist {
            guard env.watchlists.indices.contains(env.activeWatchlistIndex),
                  env.watchlists[env.activeWatchlistIndex].symbolIDs.contains(where: { SymbolCatalog.symbol(forID:$0)?.provider.requiresAPIKey == false }) else { return false }
        } else if env.selectedSymbol.provider.requiresAPIKey { return false }
        return condition == .customExpression ? MarketMetrics.matches(customConditionText,[:],syntaxOnly:true) : Double(thresholdText)?.isFinite == true
    }

    var body: some View {
        List {
            Section("Active & Saved Rules") {
                if env.alertRules.isEmpty {
                    Text("No alerts configured yet. Tap + to add a price, percentage, indicator, or custom alert.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(env.alertRules) { rule in
                        let retired = SymbolCatalog.symbol(forID:rule.symbolID)?.id != rule.symbolID
                        Toggle(isOn: Binding(
                            get: { !retired && (env.alertRules.first { $0.id == rule.id }?.isEnabled ?? false) },
                            set: {
                                guard let idx = env.alertRules.firstIndex(where:{ $0.id == rule.id }) else { return }
                                if $0 { env.alertRules[idx].lastTriggeredAt = nil }
                                env.alertRules[idx].isEnabled = $0
                                env.persistAlerts()
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(rule.symbolTicker) • \(rule.condition.rawValue)")
                                    .font(.subheadline.weight(.semibold))
                                if retired { Text("Venue unavailable. Create a new rule on an active pair.").font(.caption).foregroundStyle(.orange) }
                                if let custom = rule.customCondition, rule.condition == .customExpression {
                                    Text(custom).font(.caption).foregroundStyle(.secondary)
                                } else {
                                    Text("Threshold: \(PriceFormatter.format(rule.threshold, precision: 2))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }.disabled(retired)
                    }
                    .onDelete { offsets in
                        env.alertRules.remove(atOffsets: offsets)
                        env.persistAlerts()
                    }
                }
            }

            if !env.alertHistory.isEmpty {
                Section("Triggered History") {
                    ForEach(env.alertHistory) { evt in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(evt.message).font(.subheadline.weight(.medium))
                            Text("\(PriceFormatter.shortDateTime(evt.triggeredAt)) • Price \(PriceFormatter.format(evt.triggerPrice))")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("iOS Background Limitations") {
                Text("While active, selected crypto prices use observed trades. Other crypto rules are polled about once per minute. Technical rules use the current chart interval. Background refresh is opportunistic and can be suspended. Repeat alerts have a minimum 60 second cooldown. Cached and delayed quotes do not trigger.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }.deskList()
        .navigationTitle("Price Alerts")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showCreateAlert = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showCreateAlert) {
            NavigationStack {
                Form {
                    Section("Alert for \(env.selectedSymbol.ticker)") {
                        Picker("Condition", selection: $condition) {
                            ForEach(AlertConditionType.allCases) { Text($0.rawValue).tag($0) }
                        }
                        if condition == .indicatorCrossAbove || condition == .indicatorCrossBelow {
                            Picker("Indicator", selection: $selectedIndicator) {
                                ForEach([IndicatorType.rsi,.macd,.ema,.sma,.stochastic,.stochRSI,.adx,.cci,.roc,.mfi,.atr,.obv,.momentum,.williams,.cmf]) { Text($0.rawValue).tag($0) }
                            }
                        }
                        if condition == .customExpression {
                            Text("Try “Alert me when price is above 50000” or PRICE > RESISTANCE AND VOLUME > 100. Also supported • " + MarketMetrics.names.joined(separator:", ")).font(.caption)
                            TextField("Expression", text: $customConditionText)
                                .textInputAutocapitalization(.characters)
                        } else {
                            TextField("Threshold value", text: $thresholdText)
                                .keyboardType(.decimalPad)
                        }
                        TextField("Optional notification message",text:$message)
                        Toggle("Apply to crypto in active watchlist",isOn:$watchlist)
                        Toggle("Repeat after trigger", isOn: $repeatAlert)
                    }
                }.deskList()
                .navigationTitle("New Alert")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showCreateAlert = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            let val = Double(thresholdText) ?? 0
                            let rule = PriceAlertRule(
                                symbolID: env.selectedSymbol.id,
                                symbolTicker: env.selectedSymbol.ticker,
                                condition: condition,
                                threshold: val,
                                indicatorType: (condition == .indicatorCrossAbove || condition == .indicatorCrossBelow) ? selectedIndicator : nil,
                                customCondition: condition == .customExpression ? customConditionText : nil,
                                isEnabled: true,
                                repeatAlert: repeatAlert
                            )
                            let ids = watchlist && env.watchlists.indices.contains(env.activeWatchlistIndex)
                                ? env.watchlists[env.activeWatchlistIndex].symbolIDs : [env.selectedSymbol.id]
                            for id in ids {
                                guard let sym = SymbolCatalog.symbol(forID:id), !sym.provider.requiresAPIKey else { continue }
                                var copy = rule
                                copy.symbolID = id; copy.symbolTicker = sym.ticker
                                copy.id = UUID(); copy.notes = message
                                env.alertRules.insert(copy,at:0)
                            }
                            Task { _ = await AlertEngine.requestNotificationPermission() }
                            env.persistAlerts()
                            thresholdText = ""
                            showCreateAlert = false
                        }.disabled(!canSave)
                    }
                }
            }
        }
    }
}
