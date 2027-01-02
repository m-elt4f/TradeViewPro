import SwiftUI

enum DrawingGroup: String, CaseIterable {
    case trend = "Trend lines", levels = "Support & resistance", fib = "Fibonacci", shapes = "Shapes"
    case annotations = "Annotations", measures = "Forecasting and Measurement"
    var tools: [DrawingToolType] {
        switch self {
        case .trend: return [.trendLine,.ray,.extended,.parallelChannel]
        case .levels: return [.horizontalLine,.verticalLine,.supportResistanceZone]
        case .fib: return [.fibRetracement,.fibExtension,.fibChannel,.fibTime]
        case .shapes: return [.rectangle,.freehand,.brush,.highlight]
        case .annotations: return [.textAnnotation,.arrow]
        case .measures: return [.longPosition,.shortPosition,.positionForecast,.barsPattern,.ghostFeed,.sector,.anchoredVWAP,.fixedProfile,.anchoredProfile,.priceRange,.dateRange,.datePrice]
        }
    }
}

private struct QuickToolStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.frame(minWidth:Desk.target,minHeight:Desk.target).contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.45 : 1)
    }
}

struct QuickDrawingBar: View {
    @Environment(AppEnvironment.self) private var env
    @AppStorage("drawing.favorites") var favorites = "Trend Line|Horizontal Line|Rectangle"
    @AppStorage("drawing.snap") var magnet = false
    @State private var ratioItem:DrawingObject?
    @State private var sizing:DrawingObject?
    let edit: () -> Void

    var body: some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:0) {
                if let id = env.selectedDrawingID, let item = env.drawings.first(where:{ $0.id == id }) {
                    if [.longPosition,.shortPosition].contains(item.type) {
                        Button { ratioItem = item } label: {
                            HStack(spacing:2) {
                                Text("R:R").font(Desk.action)
                                if item.lockedRewardPerRisk != nil { Image(systemName:"lock.fill").font(Desk.caption) }
                            }.foregroundStyle(LiquidGlassTheme.actionInk)
                        }.accessibilityLabel("Risk and reward ratio").accessibilityIdentifier("drawing.ratio")
                            .disabled(item.isLocked)
                        Button("Demo risk",systemImage:"percent") { sizing = item }.accessibilityIdentifier("drawing.risk")
                    }
                    Button("Edit",systemImage:"slider.horizontal.3",action:edit)
                    Button(item.isLocked ? "Unlock" : "Lock",systemImage:item.isLocked ? "lock.open" : "lock") {
                        env.editDrawings { list in
                            if let i = list.firstIndex(where:{ $0.id == id }) { list[i].isLocked.toggle() }
                        }
                    }
                    Button("Duplicate",systemImage:"plus.square.on.square") {
                        var copy = item
                        copy.id = UUID(); copy.isLocked = false; copy.createdAt = Date()
                        let delta = (env.candles.last?.close ?? item.anchors.first?.price ?? 0)*0.002
                        for i in copy.anchors.indices {
                            if copy.type == .verticalLine { copy.anchors[i].time += env.timeframe.seconds }
                            else { copy.anchors[i].price += delta }
                        }
                        env.editDrawings { $0.append(copy) }
                        env.selectDrawing(copy)
                    }
                    Button("Hide",systemImage:"eye.slash") {
                        env.editDrawings { list in
                            if let i = list.firstIndex(where:{ $0.id == id }) { list[i].hidden = true }
                        }
                        env.selectedDrawingID = nil
                    }
                    Button("Delete",systemImage:"trash",role:.destructive) {
                        env.editDrawings { $0.removeAll { $0.id == id } }
                        env.selectedDrawingID = nil
                    }.disabled(item.isLocked)
                } else {
                    ForEach(favorites.split(separator:"|").compactMap { DrawingToolType(rawValue:String($0)) }) { tool in
                        Button(tool.rawValue,systemImage:tool.iconName) {
                            env.activeDrawingTool = env.activeDrawingTool == tool ? nil : tool
                        }.foregroundStyle(env.activeDrawingTool == tool ? Color.orange : LiquidGlassTheme.accent)
                        .accessibilityIdentifier("quick."+tool.rawValue)
                    }
                }
                Button("Snap to OHLC",systemImage:magnet ? "scope" : "circle.dashed") { magnet.toggle() }
                    .foregroundStyle(magnet ? Color.orange : Color.secondary)
                Button("Undo",systemImage:"arrow.uturn.backward") { env.historyStep(redo:false) }.disabled(env.undoStack.isEmpty)
                Button("Redo",systemImage:"arrow.uturn.forward") { env.historyStep(redo:true) }.disabled(env.redoStack.isEmpty)
            }.sheet(item:$ratioItem) { PositionRatioSheet(item:$0).deskMenu() }.sheet(item:$sizing) { RiskPlanView(item:$0).deskMenu() }.labelStyle(.iconOnly).buttonStyle(QuickToolStyle()).font(Desk.action).padding(.horizontal,6)
        }.liquidGlassPill()
    }
}

struct DrawingToolbarView: View {
    @AppStorage(CandlePreference.key) private var full = CandlePreference.defaultFull
    @AppStorage("drawing.wicks") private var wicks = true
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss

    private var symbolDrawings: [DrawingObject] {
        env.drawings.filter { $0.symbolID == env.selectedSymbol.id }
    }

    @AppStorage("drawing.snap") var magnet = false
    @AppStorage("drawing.template") var template = ""
    @AppStorage("drawing.favorites") var favorites = "Trend Line|Horizontal Line|Rectangle"
    @State private var tab = 0
    private func row(_ tool: DrawingToolType,_ names: [String]) -> some View {
        let saved = names.contains(tool.rawValue)
        return HStack {
            Button {
                env.selectedDrawingID = nil
                env.activeDrawingTool = tool
                dismiss()
            } label: {
                Label(tool.rawValue,systemImage:tool.iconName).frame(maxWidth:.infinity,minHeight:Desk.target,alignment:.leading)
                    .contentShape(Rectangle())
            }.buttonStyle(.borderless)
            Button {
                favorites = (saved ? names.filter { $0 != tool.rawValue } : names + [tool.rawValue]).joined(separator:"|")
            } label: {
                Image(systemName:saved ? "star.fill" : "star").foregroundStyle(saved ? Color.orange : .secondary)
                    .frame(width:Desk.target,height:Desk.target).contentShape(Rectangle())
            }.frame(minWidth:Desk.target,minHeight:Desk.target).buttonStyle(.borderless).accessibilityLabel("Favorite " + tool.rawValue)
        }.menuRow()
    }

    var body: some View {
        let names = favorites.components(separatedBy:"|").filter { !$0.isEmpty }
        NavigationStack {
            List {
                Picker("Drawing section",selection:$tab) {
                    Text("Tools").tag(0)
                    Text("Style").tag(1)
                    Text("Objects").tag(2)
                }.pickerStyle(.segmented).listRowBackground(Desk.menuCard)
                if tab == 0 {
                    Section("Favorites") {
                        ForEach(favorites.split(separator:"|").compactMap { DrawingToolType(rawValue:String($0)) }) { tool in row(tool,names) }
                        Text("Star a tool for quick access. Tap each anchor or drag to place a line. For positions place entry, stop and target. Patterns and ghost feeds copy a range to a third anchor. Sector uses center, radius and end angle. Forecasts are manual scenarios. VWAP and profiles use loaded bars.").font(Desk.caption).foregroundStyle(.secondary)
                    }.listRowBackground(Desk.menuCard)
                    ForEach(DrawingGroup.allCases,id:\.rawValue) { group in
                        Section(group.rawValue) { ForEach(group.tools) { tool in row(tool,names) } }.listRowBackground(Desk.menuCard)
                    }
                } else if tab == 1 {
                Section("Pen & selection") {
                    @Bindable var model = env
                    Toggle("Snap to OHLC",isOn:$magnet)
                    Toggle("One-tap candle range",isOn:$wicks)
                    if wicks {
                        Picker("Candle bounds",selection:$full) {
                            Text("Body").tag(false)
                            Text("Full Candle").tag(true)
                        }.pickerStyle(.segmented)
                        Text(full ? "Tap to measure high to low, including wicks. Drag for a manual range.":"Tap to measure the open and close. Drag for a manual range.")
                             .font(Desk.caption).foregroundStyle(.secondary)
                    }
                    TextField("Annotation",text:$model.penText)
                    Picker("Ink",selection:$model.penColor) {
                        ForEach(["#38BDF8","#10B981","#F43F5E","#FBBF24","#C084FC"],id:\.self) { value in
                            Text(value).foregroundStyle(Color(hex:value)).tag(value)
                        }
                    }
                    Text("Width \(env.penWidth.formatted()) pt")
                    Slider(value:$model.penWidth,in:0.5...8,step:0.5)
                    Text("Opacity \(env.penOpacity.formatted(.percent))")
                    Slider(value:$model.penOpacity,in:0.1...1)
                    Picker("Line style",selection:$model.penStyle) {
                        ForEach(InkStyle.allCases,id:\.self) { style in Text(style.rawValue.capitalized).tag(style) }
                    }
                    Button("Save pen template") { template = "\(env.penColor)|\(env.penWidth)" }
                    if !template.isEmpty {
                        Button("Restore pen template") {
                            let values = template.components(separatedBy:"|")
                            env.penColor = values[0]
                            env.penWidth = Double(values.last ?? "") ?? 2
                        }
                    }
                    if let id = env.selectedDrawingID {
                        Button("Apply to selected drawing") {
                            env.editDrawings { items in
                                if let i = items.firstIndex(where: { $0.id == id && !$0.isLocked }) {
                                    items[i].colorHex = env.penColor
                                    items[i].lineWidth = env.penWidth
                                    items[i].text = env.penText
                                    items[i].opacity = env.penOpacity
                                    items[i].inkStyle = env.penStyle
                                }
                            }
                            dismiss()
                        }.disabled(env.drawings.first(where:{ $0.id == id })?.isLocked != false)
                    }
                    Button("Pan chart") { env.activeDrawingTool = nil; env.selectedDrawingID = nil; dismiss() }
                }.listRowBackground(Desk.menuCard)
                } else if symbolDrawings.isEmpty {
                    ContentUnavailableView("No drawings",systemImage:"pencil.and.ruler")
                } else {
                    Section("Drawings on \(env.selectedSymbol.ticker)") {
                        ForEach(symbolDrawings) { d in
                            HStack {
                                Circle().fill(Color(hex: d.colorHex)).frame(width: 10, height: 10)
                                Button(d.type.rawValue) {
                                    env.selectDrawing(d)
                                    dismiss()
                                }.buttonStyle(.borderless)
                                Button {
                                    env.editDrawings { items in
                                        if let i = items.firstIndex(where: { $0.id == d.id }) { items[i].hidden = d.hidden != true }
                                    }
                                } label: { Image(systemName:d.hidden == true ? "eye.slash" : "eye") }.buttonStyle(.borderless)
                                Spacer()
                                Button {
                                    if let idx = env.drawings.firstIndex(where: { $0.id == d.id }) {
                                        env.editDrawings { $0[idx].isLocked.toggle() }
                                    }
                                } label: {
                                    Image(systemName: d.isLocked ? "lock.fill" : "lock.open")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { symbolDrawings[$0].id }
                            env.editDrawings { $0.removeAll { ids.contains($0.id) && !$0.isLocked } }
                        }
                        Button("Clear unlocked drawings", role: .destructive) {
                            let id = env.selectedSymbol.id
                            env.editDrawings { $0.removeAll { $0.symbolID == id && !$0.isLocked } }
                        }
                    }.listRowBackground(Desk.menuCard)
                }
            }.deskList()
            .deskTitle("Drawings")
            .onAppear { if env.selectedDrawingID != nil { tab = 1 } }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
