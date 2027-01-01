import SwiftUI

struct DrawingToolbarView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss

    private var symbolDrawings: [DrawingObject] {
        env.drawings.filter { $0.symbolID == env.selectedSymbol.id }
    }

    @AppStorage("drawing.snap") var magnet = false
    @AppStorage("drawing.template") var template = ""
    var body: some View {
        NavigationStack {
            List {
                Section("Pen & selection") {
                    @Bindable var model = env
                    Toggle("Snap to OHLC",isOn:$magnet)
                    TextField("Annotation",text:$model.penText)
                    Picker("Ink",selection:$model.penColor) {
                        ForEach(["#38BDF8","#10B981","#F43F5E","#FBBF24","#C084FC"],id:\.self) { value in
                            Text(value).foregroundStyle(Color(hex:value)).tag(value)
                        }
                    }
                    Slider(value:$model.penWidth,in:1...6)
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
                                }
                            }
                        }
                    }
                    Button("Pan chart") { env.activeDrawingTool = nil; env.selectedDrawingID = nil; dismiss() }
                    Button("Undo") {
                        if let items = env.undoStack.popLast() {
                            env.redoStack.append(env.drawings); env.drawings = items; env.persistDrawings()
                        }
                    }.disabled(env.undoStack.isEmpty)
                    Button("Redo") {
                        if let items = env.redoStack.popLast() {
                            env.undoStack.append(env.drawings); env.drawings = items; env.persistDrawings()
                        }
                    }.disabled(env.redoStack.isEmpty)
                }
                Section("Tap each anchor • Positions use entry, stop, target") {
                    ForEach(DrawingToolType.allCases) { tool in
                        Button {
                            env.selectedDrawingID = nil
                            env.activeDrawingTool = tool
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: tool.iconName)
                                    .frame(width: 24)
                                    .foregroundStyle(LiquidGlassTheme.accent)
                                Text(tool.rawValue)
                                Spacer()
                                if env.activeDrawingTool == tool {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(LiquidGlassTheme.bullish)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                if !symbolDrawings.isEmpty {
                    Section("Drawings on \(env.selectedSymbol.ticker)") {
                        ForEach(symbolDrawings) { d in
                            HStack {
                                Circle().fill(Color(hex: d.colorHex)).frame(width: 10, height: 10)
                                Button(d.type.rawValue) {
                                    env.activeDrawingTool = nil
                                    env.selectedDrawingID = d.id
                                    env.penWidth = d.lineWidth; env.penColor = d.colorHex; env.penText = d.text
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
                                        env.drawings[idx].isLocked.toggle()
                                        env.persistDrawings()
                                    }
                                } label: {
                                    Image(systemName: d.isLocked ? "lock.fill" : "lock.open")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { symbolDrawings[$0].id }
                            env.editDrawings { $0.removeAll { ids.contains($0.id) } }
                        }
                        Button("Clear All Drawings on Chart", role: .destructive) {
                            let id = env.selectedSymbol.id
                            env.editDrawings { $0.removeAll { $0.symbolID == id } }
                        }
                    }
                }
            }
            .navigationTitle("Drawings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
