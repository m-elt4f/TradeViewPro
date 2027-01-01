import SwiftUI

struct AlertsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var showCreateAlert = false
    @State private var condition: AlertConditionType = .priceAbove
    @State private var thresholdText = ""
    @State private var selectedIndicator: IndicatorType = .rsi
    @State private var customConditionText = "RSI < 30 AND PRICE > 50000"
    @State private var repeatAlert = false

    var body: some View {
        List {
            Section("Active & Saved Rules") {
                if env.alertRules.isEmpty {
                    Text("No alerts configured yet. Tap + to add a price, percentage, indicator, or custom alert.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(env.alertRules.indices, id: \.self) { idx in
                        let rule = env.alertRules[idx]
                        Toggle(isOn: Binding(
                            get: { env.alertRules[idx].isEnabled },
                            set: {
                                env.alertRules[idx].isEnabled = $0
                                env.persistAlerts()
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(rule.symbolTicker) • \(rule.condition.rawValue)")
                                    .font(.subheadline.weight(.semibold))
                                if let custom = rule.customCondition, rule.condition == .customExpression {
                                    Text(custom).font(.caption).foregroundStyle(.secondary)
                                } else {
                                    Text("Threshold: \(PriceFormatter.format(rule.threshold, precision: 2))")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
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
                Text("Alerts evaluate continuously in real time while the app is open, and periodically in the background via BGAppRefreshTask (subject to iOS battery scheduling). For mission-critical instant execution when the app is closed, use a server-side webhook.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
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
                                ForEach(IndicatorType.allCases.filter { !$0.isOverlay }) { Text($0.rawValue).tag($0) }
                            }
                        }
                        if condition == .customExpression {
                            TextField("Expression", text: $customConditionText)
                                .textInputAutocapitalization(.characters)
                        } else {
                            TextField("Threshold value", text: $thresholdText)
                                .keyboardType(.decimalPad)
                        }
                        Toggle("Repeat after trigger", isOn: $repeatAlert)
                    }
                }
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
                            env.alertRules.insert(rule, at: 0)
                            env.persistAlerts()
                            thresholdText = ""
                            showCreateAlert = false
                        }
                    }
                }
            }
        }
    }
}
