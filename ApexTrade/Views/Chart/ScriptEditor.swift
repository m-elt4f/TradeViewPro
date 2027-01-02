import SwiftUI

struct ScriptEditor: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State var config: IndicatorConfig
    @State private var validated: IndicatorConfig?
    @State private var output: IndicatorOutput?
    @State private var preview = [Candle]()
    @State private var camera = Viewport()
    @State private var message = ""
    @State private var running = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Chart rules · postfix") {
                    TextField("Name",text:Binding(get:{ config.scriptName ?? "" },set:{ config.scriptName = String($0.prefix(48)) }))
                    Toggle("Overlay on price",isOn:Binding(get:{ config.overlay ?? true },set:{ config.overlay = $0 }))
                    TextEditor(text:Binding(get:{ config.script ?? "" },set:{ config.script = String($0.prefix(3073)); config.parameters = [:] }))
                        .font(.system(.callout,design:.monospaced)).frame(minHeight:200)
                        .scrollContentBackground(.hidden).padding(8)
                        .background(Color.primary.opacity(0.055),in:RoundedRectangle(cornerRadius:14))
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                        .accessibilityIdentifier("script.source")
                    Button("Validate & Preview") { evaluate(false) }.disabled(running)
                    if running { ProgressView() }
                    if !message.isEmpty { Text(message).font(.footnote).accessibilityIdentifier("script.status") }
                    if let output,!preview.isEmpty {
                        NativeChart(data:preview,outputs:[output],type:env.selectedSymbol.daily ? .line:.candlestick,precision:env.selectedSymbol.pricePrecision,view:$camera)
                            .frame(height:205)
                    }
                    ForEach(config.parameters.keys.sorted(),id:\.self) { key in
                        ParameterControl(name:key.capitalized,value:Binding(get:{config.parameters[key] ?? 1},set:{config.parameters[key] = $0}))
                    }
                }
                Section("Quick guide") {
                    Text("Write operands before the operator. O H L C V are open, high, low, close and volume. C LAG1 reads the prior close. Try C EMA12 or C RSI14 70 >. Use + - * / > < >= <= == != AND OR NOT CROSSOVER CROSSUNDER. An input is a whole number from 1 to 500. Use SMA:fast for a named period. Editing source resets input overrides.")
                    Text("Up to two plots and one BUY and SELL rule each. Positive results mark matching bars, including the changing last bar. Rules use up to 3,000 source bars. Labels are your conditions only. No orders.")
                    Button("Load SMA example") { config.script = ChartScript.example; config.parameters = [:]; config.overlay = true }
                }.font(.footnote)
                if env.activeIndicators.contains(where:{ $0.id == config.id }) {
                    Button("Delete indicator",role:.destructive) {
                        env.activeIndicators.removeAll { $0.id == config.id }
                        env.recomputeIndicators()
                        dismiss()
                    }
                }
            }.deskList()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Custom Indicator").navigationBarTitleDisplayMode(.inline)
            .onChange(of:config) { if config != validated { output = nil; message = "" } }
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() }.disabled(running) }
                ToolbarItem(placement:.confirmationAction) { Button("Save & Run") { evaluate(true) }.disabled(running) }
            }
            .interactiveDismissDisabled(running)
        }
    }

    private func evaluate(_ commit:Bool) {
        running = true
        let item = config, bars = env.candles
        Task {
            defer { running = false }
            do {
                let result = try await Task.detached(priority:.userInitiated) { try ChartScript.run(item,on:bars) }.value
                guard config == item else { return }
                var saved = result.config
                if commit {
                    saved.isEnabled = true
                    if let index = env.activeIndicators.firstIndex(where:{ $0.id == item.id }) { env.activeIndicators[index] = saved }
                    else { env.activeIndicators.append(saved) }
                    env.recomputeIndicators()
                    dismiss()
                } else {
                    validated = saved
                    config = saved
                    preview = Array(bars.suffix(3000))
                    output = result.output
                    message = bars.isEmpty ? "Valid · no candles to preview" : "Valid · "+String(preview.count)+" source bars"
                }
            } catch { message = error.localizedDescription }
        }
    }
}
