import SwiftUI

struct DrawingToolbarView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss

    private var symbolDrawings: [DrawingObject] {
        env.drawings.filter { $0.symbolID == env.selectedSymbol.id }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Drawing Tools (14 Tools)") {
                    ForEach(DrawingToolType.allCases) { tool in
                        Button {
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
                                Text(d.type.rawValue)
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
                            env.drawings.removeAll { ids.contains($0.id) }
                            env.persistDrawings()
                        }
                        Button("Clear All Drawings on Chart", role: .destructive) {
                            env.drawings.removeAll { $0.symbolID == env.selectedSymbol.id }
                            env.persistDrawings()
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
