import SwiftUI

struct IndicatorPickerView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var templateName = ""
    @State private var showSaveTemplate = false

    private var filteredTypes: [IndicatorType] {
        if searchText.isEmpty { return IndicatorType.allCases }
        return IndicatorType.allCases.filter { $0.rawValue.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            List {
                if !env.activeIndicators.isEmpty {
                    Section("Active Indicators") {
                        ForEach(env.activeIndicators.indices, id: \.self) { idx in
                            ActiveIndicatorRow(config: Binding(
                                get: { env.activeIndicators[idx] },
                                set: {
                                    env.activeIndicators[idx] = $0
                                    env.recomputeIndicators()
                                }
                            ))
                        }
                        .onDelete { offsets in
                            env.activeIndicators.remove(atOffsets: offsets)
                            env.recomputeIndicators()
                        }
                    }
                }

                if !env.indicatorTemplates.isEmpty {
                    Section("Saved Templates") {
                        ForEach(env.indicatorTemplates) { tmpl in
                            Button {
                                env.activeIndicators = tmpl.indicators
                                env.recomputeIndicators()
                                dismiss()
                            } label: {
                                HStack {
                                    Text(tmpl.name).font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text("\(tmpl.indicators.count) indicators")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                Section("Add Indicator (All 21 Supported)") {
                    ForEach(filteredTypes) { type in
                        Button {
                            let cfg = IndicatorConfig(type: type)
                            env.activeIndicators.append(cfg)
                            env.recomputeIndicators()
                        } label: {
                            HStack {
                                Circle()
                                    .fill(Color(hex: type.defaultColorHex))
                                    .frame(width: 10, height: 10)
                                Text(type.rawValue)
                                Spacer()
                                Text(type.isOverlay ? "Overlay" : "Pane")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(LiquidGlassTheme.accent)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search indicators…")
            .navigationTitle("Indicators")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Save Template") { showSaveTemplate = true }
                        .disabled(env.activeIndicators.isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Save Indicator Template", isPresented: $showSaveTemplate) {
                TextField("Template name", text: $templateName)
                Button("Save") {
                    let name = templateName.trimmingCharacters(in: .whitespaces)
                    env.saveIndicatorTemplate(named: name.isEmpty ? "Template \(env.indicatorTemplates.count + 1)" : name)
                    templateName = ""
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}

private struct ActiveIndicatorRow: View {
    @Binding var config: IndicatorConfig

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Toggle(config.displayLabel, isOn: $config.isEnabled)
                    .font(.subheadline.weight(.semibold))
            }
            if !config.parameters.isEmpty {
                ForEach(config.parameters.keys.sorted(), id: \.self) { key in
                    let value = config.parameters[key] ?? 1
                    HStack {
                        Text(key.capitalized).font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Stepper(
                            String(format: value.rounded() == value ? "%.0f" : "%.2f", value),
                            value: Binding(
                                get: { config.parameters[key] ?? 1 },
                                set: { config.parameters[key] = max(0.01, $0) }
                            ),
                            step: value < 1 ? 0.01 : 1
                        )
                        .font(.caption.monospacedDigit())
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}
