import SwiftUI

struct IndicatorPickerView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var templateName = ""
    @State private var showSaveTemplate = false

    @State private var editor: IndicatorConfig?
    private var filteredTypes: [IndicatorType] {
        if searchText.isEmpty { return IndicatorType.allCases }
        return IndicatorType.allCases.filter { $0.rawValue.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            List {
                Button {
                    var new = IndicatorConfig(type:.custom)
                    new.scriptName = "SMA crossover"
                    new.script = ChartScript.example
                    new.overlay = true
                    editor = new
                } label: { Label("Custom Indicator",systemImage:"chevron.left.forwardslash.chevron.right") }
                .accessibilityIdentifier("indicator.custom").listRowBackground(Desk.menuCard)
                if !env.activeIndicators.isEmpty {
                    Section("Active Indicators") {
                        ForEach(env.activeIndicators) { indicator in
                            VStack(alignment:.leading) {
                            if indicator.script != nil {
                                Button("Edit "+indicator.displayLabel) { editor = indicator }.buttonStyle(.borderless).frame(minHeight:Desk.target).foregroundStyle(LiquidGlassTheme.actionInk)
                            }
                            ActiveIndicatorRow(config: Binding(
                                get: { env.activeIndicators.first { $0.id == indicator.id } ?? indicator },
                                set: {
                                    guard let idx = env.activeIndicators.firstIndex(where:{ $0.id == indicator.id }) else { return }
                                    env.activeIndicators[idx] = $0
                                    env.recomputeIndicators()
                                }
                            ))
                            }.menuRow()
                        }
                        .onMove { env.activeIndicators.move(fromOffsets:$0,toOffset:$1); env.recomputeIndicators() }
                        .onDelete { offsets in
                            env.activeIndicators.remove(atOffsets: offsets)
                            env.recomputeIndicators()
                        }
                    }.listRowBackground(Desk.menuCard)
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
                                    Text(tmpl.name).font(Desk.action)
                                    Spacer()
                                    Text("\(tmpl.indicators.count) indicators")
                                         .font(Desk.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }.listRowBackground(Desk.menuCard)
                }

                Section("Add indicator") {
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
                                    .font(Desk.badge)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(LiquidGlassTheme.accent)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }.listRowBackground(Desk.menuCard)
            }.deskList()
            .searchable(text: $searchText, prompt: "Search indicators…")
            .deskTitle("Indicators")
            .sheet(item:$editor) { item in ScriptEditor(config:item) }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Save Template") { showSaveTemplate = true }
                        .disabled(env.activeIndicators.isEmpty)
                }
                ToolbarItem(placement:.topBarTrailing) { EditButton() }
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
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Toggle(config.displayLabel, isOn: $config.isEnabled)
                    .font(Desk.action).frame(minHeight:Desk.target)
            }
            Picker("Color",selection:$config.colorHex) {
                ForEach(Array(Set([config.type.defaultColorHex,"#38BDF8","#F59E0B","#F43F5E","#10B981","#C084FC"])).sorted(),id:\.self) { hex in
                    Text(hex).foregroundStyle(Color(hex:hex)).tag(hex)
                }
            }.frame(minHeight:36)
            if config.script != nil {
                Picker("Second plot",selection:$config.secondaryColorHex) {
                    ForEach(["#38BDF8","#F59E0B","#F43F5E","#10B981","#C084FC"],id:\.self) { hex in
                        Text(hex).foregroundStyle(Color(hex:hex)).tag(hex)
                    }
                }
            }
            ParameterControl(name:"Width",value:$config.lineWidth,range:0.5...6,step:0.25)
            if config.type == .custom && config.script == nil {
                TextField("Formula",text:Binding(get:{config.formula ?? "C RSI14 EMA5"},set:{ config.formula = $0 }))
                    .autocorrectionDisabled().textInputAutocapitalization(.characters)
                Text("Postfix • O H L C V, numbers, + − * /, SMA20 EMA12 RSI14 WMA9 LAG1. Chain studies with C RSI14 EMA5.").font(Desk.caption)
                if (try? Formula.evaluate(config.formula ?? "C RSI14 EMA5",on:[])) == nil {
                    Text("Check the formula").foregroundStyle(.orange)
                }
            }
            if !config.parameters.isEmpty {
                ForEach(config.parameters.keys.sorted(), id: \.self) { key in
                    let value = config.parameters[key] ?? 1
                    let fractional = ["step","maxStep","multiplier","stdDev","percent"].contains(key)
                    ParameterControl(name:key.capitalized,value:Binding(
                        get:{ config.parameters[key] ?? 1 },
                        set:{ config.parameters[key] = $0 }
                    ),range:(fractional ? 0.01:1)...500,step:fractional && value <= 1 ? 0.01:1)
                }
            }
        }
        .padding(.vertical, 5).accessibilityElement(children:.contain)
    }
}

struct ParameterControl: View {
    let name:String
    @Binding var value:Double
    var range:ClosedRange<Double> = 1...500
    var step:Double = 1
    private func adjust(_ up:Bool) -> some View {
        Button {
            let next = (value + (up ? step : -step)) * 100
            value = min(range.upperBound,max(range.lowerBound,next.rounded()/100))
        } label: {
            Image(systemName:up ? "plus":"minus").font(Desk.action)
                .frame(width:Desk.target,height:Desk.target).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(up ? value >= range.upperBound:value <= range.lowerBound)
        .accessibilityLabel((up ? "Increase ":"Decrease ")+name)
        .accessibilityIdentifier("param."+name+(up ? ".plus":".minus"))
    }
    var body: some View {
        ViewThatFits(in:.horizontal) {
            HStack { title.fixedSize(); Spacer(); controls.fixedSize() }
            VStack(alignment:.leading,spacing:6) { title; controls }
        }.accessibilityElement(children:.contain)
    }
    private var title:some View { Text(name).font(Desk.action) }
    private var controls:some View {
        HStack(spacing:0) {
            adjust(false)
            Text(value.formatted(.number.precision(.fractionLength(0...2))))
                 .font(Desk.body.monospacedDigit().weight(.semibold)).frame(minWidth:54)
                .accessibilityIdentifier("param."+name+".value")
            adjust(true)
        }.background { Capsule().fill(Color.primary.opacity(0.07)).padding(.vertical,5) }
    }
}
