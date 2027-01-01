import SwiftUI

/// Interactive SwiftUI overlay rendering all 14 drawing tools with tap-to-place, drag-to-move, selection, and deletion.
struct NativeDrawingOverlay: View {
    let symbolID: String
    @Binding var drawings: [DrawingObject]
    @Binding var activeTool: DrawingToolType?
    @Binding var selectedDrawingID: UUID?
    let minPrice: Double
    let maxPrice: Double
    let onCommit: () -> Void

    @State private var pendingAnchors: [DrawingAnchor] = []
    @State private var dragBaseAnchors: [UUID: [DrawingAnchor]] = [:]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Capture taps only when a drawing tool is armed
                if activeTool != nil {
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onEnded { value in
                                    handleTap(at: value.location, in: geo.size)
                                }
                        )
                }

                // Render persisted drawings
                Canvas { context, size in
                    for drawing in drawings where drawing.symbolID == symbolID {
                        draw(drawing, in: &context, size: size)
                    }
                }
                .allowsHitTesting(false)

                // Render draggable anchor handles for selection & editing
                ForEach(drawings.indices, id: \.self) { idx in
                    if drawings[idx].symbolID == symbolID {
                        let d = drawings[idx]
                        ForEach(d.anchors.indices, id: \.self) { aIdx in
                            let anchor = d.anchors[aIdx]
                            let pt = point(from: anchor, in: geo.size)
                            Circle()
                                .fill(d.id == selectedDrawingID ? LiquidGlassTheme.accent : Color(hex: d.colorHex))
                                .frame(width: d.id == selectedDrawingID ? 14 : 9, height: d.id == selectedDrawingID ? 14 : 9)
                                .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                                .position(pt)
                                .onTapGesture {
                                    selectedDrawingID = d.id
                                }
                                .gesture(
                                    DragGesture()
                                        .onChanged { value in
                                            guard !drawings[idx].isLocked else { return }
                                            selectedDrawingID = d.id
                                            let nx = max(0, min(1, value.location.x / max(1, geo.size.width)))
                                            let ny = max(0, min(1, value.location.y / max(1, geo.size.height)))
                                            let price = maxPrice - ny * (maxPrice - minPrice)
                                            drawings[idx].anchors[aIdx].normalizedX = nx
                                            drawings[idx].anchors[aIdx].normalizedY = ny
                                            drawings[idx].anchors[aIdx].price = price
                                            drawings[idx].updatedAt = Date()
                                        }
                                        .onEnded { _ in
                                            onCommit()
                                        }
                                )
                        }
                    }
                }

                // Status banner while placing multi-anchor drawing
                if let tool = activeTool {
                    VStack {
                        Text("Tap to place \(tool.rawValue) (\(pendingAnchors.count)/\(tool.requiredAnchorCount))")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .liquidGlassPill(isActive: true)
                            .padding(.top, 36)
                        Spacer()
                    }
                }
            }
        }
    }

    private func handleTap(at location: CGPoint, in size: CGSize) {
        guard let tool = activeTool else { return }
        let nx = max(0, min(1, location.x / max(1, size.width)))
        let ny = max(0, min(1, location.y / max(1, size.height)))
        let price = maxPrice - ny * (maxPrice - minPrice)
        let anchor = DrawingAnchor(time: Date().timeIntervalSince1970, price: price, normalizedX: nx, normalizedY: ny)
        pendingAnchors.append(anchor)

        if pendingAnchors.count >= tool.requiredAnchorCount {
            let newDrawing = DrawingObject(
                symbolID: symbolID,
                type: tool,
                anchors: pendingAnchors,
                colorHex: defaultColor(for: tool),
                text: tool == .textAnnotation ? "Note" : ""
            )
            drawings.append(newDrawing)
            selectedDrawingID = newDrawing.id
            pendingAnchors.removeAll()
            activeTool = nil
            onCommit()
        }
    }

    private func point(from anchor: DrawingAnchor, in size: CGSize) -> CGPoint {
        CGPoint(x: anchor.normalizedX * size.width, y: anchor.normalizedY * size.height)
    }

    private func draw(_ d: DrawingObject, in ctx: inout GraphicsContext, size: CGSize) {
        let color = Color(hex: d.colorHex).opacity(d.opacity)
        let pts = d.anchors.map { point(from: $0, in: size) }
        guard let p1 = pts.first else { return }

        let stroke = StrokeStyle(lineWidth: d.id == selectedDrawingID ? d.lineWidth + 1.0 : d.lineWidth)

        switch d.type {
        case .horizontalLine:
            var path = Path()
            path.move(to: CGPoint(x: 0, y: p1.y))
            path.addLine(to: CGPoint(x: size.width, y: p1.y))
            ctx.stroke(path, with: .color(color), style: stroke)
            ctx.draw(Text(PriceFormatter.format(d.anchors[0].price)).font(.caption2.bold()).foregroundColor(color), at: CGPoint(x: 42, y: p1.y - 10))

        case .verticalLine:
            var path = Path()
            path.move(to: CGPoint(x: p1.x, y: 0))
            path.addLine(to: CGPoint(x: p1.x, y: size.height))
            ctx.stroke(path, with: .color(color), style: stroke)

        case .trendLine, .arrow:
            guard pts.count >= 2 else { return }
            let p2 = pts[1]
            var path = Path()
            path.move(to: p1)
            path.addLine(to: p2)
            ctx.stroke(path, with: .color(color), style: stroke)
            if d.type == .arrow {
                let angle = atan2(p2.y - p1.y, p2.x - p1.x)
                let len: CGFloat = 12
                var head = Path()
                head.move(to: p2)
                head.addLine(to: CGPoint(x: p2.x - len * cos(angle - .pi / 6), y: p2.y - len * sin(angle - .pi / 6)))
                head.move(to: p2)
                head.addLine(to: CGPoint(x: p2.x - len * cos(angle + .pi / 6), y: p2.y - len * sin(angle + .pi / 6)))
                ctx.stroke(head, with: .color(color), style: stroke)
            }

        case .ray:
            guard pts.count >= 2 else { return }
            let p2 = pts[1]
            let dx = p2.x - p1.x, dy = p2.y - p1.y
            let far = CGPoint(x: p1.x + dx * 10, y: p1.y + dy * 10)
            var path = Path()
            path.move(to: p1)
            path.addLine(to: far)
            ctx.stroke(path, with: .color(color), style: stroke)

        case .rectangle, .supportResistanceZone, .priceRange:
            guard pts.count >= 2 else { return }
            let p2 = pts[1]
            let rect = CGRect(x: min(p1.x, p2.x), y: min(p1.y, p2.y), width: abs(p2.x - p1.x), height: abs(p2.y - p1.y))
            ctx.fill(Path(rect), with: .color(color.opacity(d.type == .supportResistanceZone ? 0.22 : 0.14)))
            ctx.stroke(Path(rect), with: .color(color), style: stroke)
            if d.type == .priceRange {
                let delta = d.anchors[1].price - d.anchors[0].price
                let pct = d.anchors[0].price != 0 ? (delta / d.anchors[0].price) * 100.0 : 0
                let label = "\(delta >= 0 ? "+" : "")\(PriceFormatter.format(delta)) (\(PriceFormatter.signedPercent(pct)))"
                ctx.draw(Text(label).font(.caption2.bold()).foregroundColor(color), at: CGPoint(x: rect.midX, y: rect.midY))
            }

        case .parallelChannel:
            guard pts.count >= 3 else { return }
            let p2 = pts[1], p3 = pts[2]
            let offsetY = p3.y - p1.y
            var line1 = Path()
            line1.move(to: p1); line1.addLine(to: p2)
            var line2 = Path()
            line2.move(to: CGPoint(x: p1.x, y: p1.y + offsetY))
            line2.addLine(to: CGPoint(x: p2.x, y: p2.y + offsetY))
            ctx.stroke(line1, with: .color(color), style: stroke)
            ctx.stroke(line2, with: .color(color), style: stroke)

        case .fibRetracement, .fibExtension:
            guard pts.count >= 2 else { return }
            let p2 = pts[1]
            let ratios = d.type == .fibRetracement ? [0.0, 0.236, 0.382, 0.5, 0.618, 0.786, 1.0] : [0.0, 0.618, 1.0, 1.272, 1.618, 2.618]
            let minX = min(p1.x, p2.x), maxX = max(p1.x, p2.x)
            for r in ratios {
                let y = p1.y + (p2.y - p1.y) * r
                var line = Path()
                line.move(to: CGPoint(x: minX, y: y))
                line.addLine(to: CGPoint(x: maxX, y: y))
                ctx.stroke(line, with: .color(color.opacity(0.8)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                let priceVal = d.anchors[0].price + (d.anchors[1].price - d.anchors[0].price) * r
                ctx.draw(Text("\(String(format: "%.1f%%", r * 100)) \(PriceFormatter.format(priceVal))").font(.system(size: 9, weight: .semibold)).foregroundColor(color), at: CGPoint(x: minX + 46, y: y - 7))
            }

        case .longPosition, .shortPosition:
            guard pts.count >= 2 else { return }
            let p2 = pts[1]
            let width = max(60, abs(p2.x - p1.x))
            let leftX = min(p1.x, p2.x)
            let rewardRect = CGRect(x: leftX, y: min(p1.y, p2.y), width: width, height: abs(p2.y - p1.y))
            let riskHeight = abs(p2.y - p1.y) * 0.5
            let riskY = d.type == .longPosition ? max(p1.y, p2.y) : min(p1.y, p2.y) - riskHeight
            let riskRect = CGRect(x: leftX, y: riskY, width: width, height: riskHeight)

            ctx.fill(Path(rewardRect), with: .color(LiquidGlassTheme.bullish.opacity(0.24)))
            ctx.fill(Path(riskRect), with: .color(LiquidGlassTheme.bearish.opacity(0.24)))
            ctx.stroke(Path(rewardRect), with: .color(LiquidGlassTheme.bullish), style: stroke)
            ctx.stroke(Path(riskRect), with: .color(LiquidGlassTheme.bearish), style: stroke)
            ctx.draw(Text(d.type == .longPosition ? "LONG • R:R 2.0" : "SHORT • R:R 2.0").font(.caption2.bold()).foregroundColor(.white), at: CGPoint(x: rewardRect.midX, y: p1.y - 8))

        case .textAnnotation:
            let label = d.text.isEmpty ? "Annotation" : d.text
            ctx.draw(Text(label).font(.caption.bold()).foregroundColor(color), at: p1)
        }
    }

    private func defaultColor(for tool: DrawingToolType) -> String {
        switch tool {
        case .longPosition: return "#10B981"
        case .shortPosition: return "#F43F5E"
        case .fibRetracement, .fibExtension: return "#FBBF24"
        case .supportResistanceZone: return "#A78BFA"
        default: return "#38BDF8"
        }
    }
}
