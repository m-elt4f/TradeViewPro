import SwiftUI

struct PositionRatioSheet:View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    let item:DrawingObject
    @State private var risk = "1"
    @State private var reward = "2"
    @State private var targetFixed = false
    @State private var lock = false
    @State private var changed = false
    private let presets = ["1:1","1:2","1:3","1:4","2:1","3:1"]

    private var ratio:Double? {
        func read(_ text:String) -> Double? {
            let localized = text.map { ch in ch.wholeNumberValue.map { String($0) } ?? String(ch) }.joined()
            return Double(localized.replacingOccurrences(of:",",with:".").replacingOccurrences(of:"٫",with:"."))
        }
        guard let r = read(risk),let w = read(reward),r.isFinite,w.isFinite,r > 0,w > 0 else { return nil }
        return w/r
    }
    private var result:DrawingObject? {
        guard let ratio else { return nil }
        var updated = item
        if changed {
            let tick = pow(10.0,-Double(env.selectedSymbol.pricePrecision))
            guard let adjusted = item.adjusted(ratio:ratio,fixedTarget:targetFixed,tick:tick) else { return nil }
            updated = adjusted
        } else if PositionPlan(item) == nil { return nil }
        let requested = changed ? ratio:(item.lockedRewardPerRisk ?? PositionPlan(item)?.ratio ?? ratio)
        updated.lockedRewardPerRisk = lock ? requested:nil
        updated.keepTarget = targetFixed
        return updated
    }
    private func field(_ label:String,_ value:Binding<String>) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(Desk.caption).foregroundStyle(.secondary)
            TextField(label,text:Binding(get:{value.wrappedValue},set:{value.wrappedValue = $0; changed = true}))
                .keyboardType(.decimalPad).textFieldStyle(.roundedBorder).monospacedDigit()
        }
    }
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Hold fixed",selection:$targetFixed) {
                        Text("Keep stop").tag(false)
                        Text("Keep target").tag(true)
                    }.pickerStyle(.segmented)
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:76))]) {
                        ForEach(presets,id:\.self) { pair in
                            Button {
                                let parts = pair.components(separatedBy:":")
                                risk = parts[0]; reward = parts[1]; changed = true
                            } label: {
                                Text(pair).monospacedDigit().frame(maxWidth:.infinity,minHeight:Desk.target)
                                    .background(risk+":"+reward == pair ? LiquidGlassTheme.actionInk.opacity(0.19):Color.primary.opacity(0.07),in:RoundedRectangle(cornerRadius:12))
                            }.buttonStyle(.borderless).accessibilityIdentifier("ratio."+pair)
                        }
                    }
                    HStack { field("Risk",$risk); Text(":").padding(.top,18); field("Reward",$reward) }
                    HStack {
                        Text("Lock ratio while dragging").fixedSize(horizontal:false,vertical:true)
                        Spacer()
                        Toggle("Lock ratio while dragging",isOn:$lock)
                            .labelsHidden().fixedSize().frame(minHeight:Desk.target)
                            .accessibilityIdentifier("ratio.lock")
                    }
                } footer: {
                    Text("Drag either level to move the opposite level when locked. Entry only changes if you move it or the whole drawing.")
                }
                Section("Preview · "+item.type.rawValue) {
                    if let updated = result,let p = PositionPlan(updated) {
                        LabeledContent("Entry",value:Study.price(p.entry))
                        LabeledContent("Stop",value:Study.price(p.stop)).foregroundStyle(LiquidGlassTheme.bearish)
                        LabeledContent("Target",value:Study.price(p.target)).foregroundStyle(LiquidGlassTheme.bullish)
                        LabeledContent("After rounding",value:String(format:"1 : %.4g",p.ratio))
                    } else {
                        Text("Use positive values. Check the fixed level is on the correct side of entry and both distances are at least one price tick.").foregroundStyle(.secondary)
                    }
                }
            }.deskList().scrollDismissesKeyboard(.interactively)
            .deskTitle("Risk : Reward")
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Apply") {
                        guard var next = result else { return }
                        next.updatedAt = Date()
                        env.editDrawings { list in
                            if let index = list.firstIndex(where:{ $0.id == item.id && !$0.isLocked }) { list[index] = next }
                        }
                        dismiss()
                    }.disabled(result == nil).accessibilityIdentifier("ratio.apply")
                }
            }
            .onAppear {
                targetFixed = item.keepTarget == true
                lock = item.lockedRewardPerRisk != nil
                if let r = item.lockedRewardPerRisk ?? PositionPlan(item)?.ratio { reward = String(format:"%.6g",r) }
            }
        }
    }
}
