import SwiftUI

struct Viewport: Equatable {
    var bars = 68.0
    var offset = 0
    var vertical = 1.0
    var cursor: Date?
}

struct ChartFrame {
    let rows: ArraySlice<Candle>
    let width, height, dx, bottom: CGFloat
    let low, span, base: Double
    let scale: String

    init(_ data: [Candle], _ view: Viewport, _ size: CGSize, _ mode: String, oscillator: Bool) {
        let end = max(min(1,data.count), data.count - min(view.offset, max(0,data.count-8)))
        let slice = data.prefix(end).suffix(Int(view.bars))
        rows = slice
        width = max(1, size.width - (size.width > 240 ? 70 : 6))
        height = max(1, size.height - 22)
        bottom = max(4, height * (oscillator ? 0.74 : 1))
        dx = width / Double(max(1,slice.count))
        let minP = slice.map(\.low).min() ?? 0
        let maxP = slice.map(\.high).max() ?? 1
        let useLog = mode == "Log" && minP > 0
        scale = useLog ? "Log" : (mode == "Log" ? "Linear" : mode)
        let a = useLog ? log(minP) : minP
        let b = useLog ? log(maxP) : maxP
        base = slice.first?.open ?? 1
        let range = max(b-a, abs(a)*0.0001, 0.00000001) * 1.22 / view.vertical
        span = range
        low = (a+b-range)/2
    }

    func x(_ index: Int) -> CGFloat { (Double(index - rows.startIndex) + 0.5) * dx }
    func y(_ price: Double) -> CGFloat {
        let value = scale == "Log" ? log(max(1e-20,price)) : price
        return bottom * (1 - (value - low)/span)
    }
    func price(_ y: CGFloat) -> Double {
        let value = low + (1-y/bottom) * span
        return scale == "Log" ? exp(value) : value
    }
    func index(_ time: Double) -> Int {
        var a = rows.startIndex, b = rows.endIndex
        while a < b {
            let m = (a+b)/2
            if rows[m].timestamp.timeIntervalSince1970 < time { a = m+1 } else { b = m }
        }
        if a == rows.startIndex, let first = rows.first, first.timestamp.timeIntervalSince1970 > time { return a-1 }
        return a
    }
    func anchor(_ p: CGPoint, magnet: Bool) -> DrawingAnchor {
        let i = min(rows.endIndex-1,max(rows.startIndex,rows.startIndex + Int(p.x/dx)))
        let c = rows[i]
        let amount = price(p.y)
        let snapped = [c.open,c.close,c.low,c.high].min { abs($0-amount) < abs($1-amount) }
        return DrawingAnchor(time:c.timestamp.timeIntervalSince1970, price:magnet ? snapped ?? amount : amount,
                             normalizedX:p.x/width,normalizedY:p.y/bottom)
    }
    func point(_ a: DrawingAnchor) -> CGPoint { CGPoint(x:x(index(a.time)),y:y(a.price)) }
}

extension GraphicsContext {
    func line(_ p: CGPoint, _ q: CGPoint, _ color: Color, _ weight: CGFloat = 1, dash: [CGFloat] = []) {
        var path = Path()
        path.move(to:p); path.addLine(to:q)
        stroke(path,with:.color(color),style:StrokeStyle(lineWidth:weight,lineCap:.round,dash:dash))
    }
    func note(_ text: String, x: CGFloat, y: CGFloat, color: Color = .secondary, anchor: UnitPoint = .leading) {
        draw(Text(text).font(.system(size:10,weight:.medium,design:.monospaced)).foregroundColor(color),
             at:CGPoint(x:x,y:y),anchor:anchor)
    }
}

struct NativeChart: View {
    @Environment(AppEnvironment.self) var env
    let data: [Candle]
    let outputs: [IndicatorOutput]
    let type: ChartType
    let precision: Int
    @Binding var view: Viewport
    var editable = false
    var findings: [Finding] = []
    @State private var start: Viewport?
    @State private var moving: Int?
    @State private var draft: [DrawingAnchor] = []
    @State private var original: [DrawingObject]?
    @AppStorage("chart.scale") private var scale = "Linear"
    @AppStorage("chart.up") private var up = "#13BB94"
    @AppStorage("chart.down") private var down = "#F43F5E"
    @AppStorage("drawing.snap") private var magnet = false

    var body: some View {
        GeometryReader { geo in
            let frame = ChartFrame(data, view, geo.size, scale, oscillator: outputs.contains { !$0.isOverlay })
            let drawings = editable ? env.drawings.filter { $0.symbolID == env.selectedSymbol.id && $0.hidden != true } : []
            let selected = editable ? env.selectedDrawingID : nil
            Canvas { context, size in
                guard !frame.rows.isEmpty else { return }
                render(&context, frame)
                for item in drawings { context.paint(item, in:frame, selected:item.id == selected) }
                for a in draft {
                    let p = frame.point(a)
                    context.fill(Path(ellipseIn:CGRect(x:p.x-4,y:p.y-4,width:8,height:8)), with:.color(.cyan))
                }
            }
            .contentShape(Rectangle())
            .gesture(drag(frame))
            .simultaneousGesture(MagnifyGesture().onChanged { value in
                let initial = start ?? view
                start = initial
                view.bars = max(8,min(1600, initial.bars / value.magnification))
            }.onEnded { _ in start = nil })
            .onTapGesture(count:2) { view = Viewport() }
            .onChange(of: env.activeDrawingTool) { draft = [] }
            .sensoryFeedback(.selection, trigger: view.cursor)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Price chart")
            .accessibilityValue(frame.rows.last.map { PriceFormatter.format($0.close,precision:precision) } ?? "No data")
        }
        .clipped()
    }

    private func drag(_ f: ChartFrame) -> some Gesture {
        DragGesture(minimumDistance:0).onChanged { v in
            guard !f.rows.isEmpty else { return }
            if start == nil {
                start = view
                if editable, let item = env.drawings.first(where: { $0.id == env.selectedDrawingID && !$0.isLocked && $0.hidden != true }) {
                    moving = item.anchors.indices.min { distance(f.point(item.anchors[$0]),v.startLocation) < distance(f.point(item.anchors[$1]),v.startLocation) }
                    if let moving, distance(f.point(item.anchors[moving]), v.startLocation) > 28 { self.moving = nil }
                    if moving != nil { original = env.drawings }
                }
            }
            if editable, let tool = env.activeDrawingTool {
                if tool.free { draft.append(f.anchor(v.location,magnet:false)) }
            } else if let moving, let i = env.drawings.firstIndex(where: { $0.id == env.selectedDrawingID }),
                      env.drawings[i].anchors.indices.contains(moving) {
                env.drawings[i].anchors[moving] = f.anchor(v.location,magnet:magnet)
            } else if let start {
                if v.startLocation.x > f.width {
                    view.vertical = max(0.25,min(5,start.vertical * exp(-v.translation.height/140)))
                } else if abs(v.translation.width) > 7 && start.cursor == nil {
                    view.offset = max(0,min(data.count-8,start.offset + Int(v.translation.width/f.dx)))
                    view.cursor = nil
                } else {
                    view.cursor = Date(timeIntervalSince1970:f.anchor(v.location,magnet:false).time)
                }
            }
        }.onEnded { v in
            defer { start = nil; moving = nil; original = nil }
            guard !f.rows.isEmpty else { return }
            if editable, let tool = env.activeDrawingTool {
                if !tool.free { draft.append(f.anchor(v.location,magnet:magnet)) }
                guard draft.count >= tool.requiredAnchorCount else { return }
                let item = DrawingObject(symbolID:env.selectedSymbol.id,type:tool,anchors:draft,
                                         colorHex:env.penColor,lineWidth:env.penWidth,text:env.penText)
                env.editDrawings { $0.append(item) }
                env.selectedDrawingID = item.id
                env.activeDrawingTool = nil
                draft = []
            } else if let original {
                env.recordDrawingChange(original)
            } else if start?.cursor != nil && distance(v.startLocation,v.location) < 4 {
                view.cursor = nil
            }
        }
    }

    private func distance(_ p: CGPoint, _ q: CGPoint) -> Double { hypot(p.x-q.x,p.y-q.y) }

    private func render(_ g: inout GraphicsContext, _ f: ChartFrame) {
        guard let first = f.rows.first, let last = f.rows.last else { return }
        let green = Color(hex:up), red = Color(hex:down)
        let grid = Color.secondary.opacity(0.16)
        let divisions = max(2,Int(f.bottom/62))
        for i in 0...divisions {
            let y = max(8,min(f.bottom-8,f.bottom * Double(i)/Double(divisions)))
            g.line(CGPoint(x:0,y:y), CGPoint(x:f.width,y:y), grid)
            let p = f.price(y)
            let label = f.scale == "Percent" && f.base != 0 ? PriceFormatter.signedPercent((p/f.base-1)*100) : PriceFormatter.format(p,precision:precision)
            g.note(label,x:f.width+4,y:y)
        }
        let maxVolume = f.rows.map(\.volume).max() ?? 0
        var plot = g
        plot.clip(to:Path(CGRect(x:0,y:0,width:f.width,height:f.bottom)))
        var previous: CGPoint?
        for i in f.rows.indices {
            let c = f.rows[i], x = f.x(i), y = f.y(c.close), o = f.y(c.open)
            let color = c.isBullish ? green : red
            let ratio = maxVolume > 0 ? c.volume/maxVolume : 0
            let w = max(0.6, f.dx * (type == .volume ? 0.2 + 0.78 * sqrt(ratio) : 0.72))
            let rect = CGRect(x:x-w/2,y:min(y,o),width:w,height:max(0.8,abs(y-o)))
            let end = CGPoint(x:x,y:y)
            let high = CGPoint(x:x,y:f.y(c.high)), low = CGPoint(x:x,y:f.y(c.low))
            switch type {
            case .line, .area, .baseline:
                let tint = type == .baseline ? (c.close >= first.open ? green : red) : LiquidGlassTheme.accent
                if let prev = previous {
                    plot.line(prev,end,tint,1.8)
                    if type != .line {
                        let base = type == .area ? f.bottom : f.y(first.open)
                        var path = Path()
                        path.addLines([prev,end,CGPoint(x:x,y:base),CGPoint(x:prev.x,y:base)])
                        path.closeSubpath()
                        plot.fill(path,with:.color(tint.opacity(0.16)))
                    }
                }
            case .bars:
                plot.line(high,low,color)
                plot.line(CGPoint(x:x-w/2,y:o),CGPoint(x:x,y:o),color)
                plot.line(end,CGPoint(x:x+w/2,y:y),color)
            case .kagi:
                if let prev = previous { plot.line(prev,CGPoint(x:x,y:o),color) }
                plot.line(high,low,color,c.isBullish ? 2.8 : 1)
            case .pointFigure:
                let step = max(3,min(15,w))
                for cy in stride(from:max(0,rect.minY)+step/2,through:min(rect.maxY+step/2,f.bottom),by:step) {
                    plot.note(c.isBullish ? "×" : "○",x:x,y:cy,color:color,anchor:.center)
                }
            default:
                plot.line(high,CGPoint(x:x,y:rect.minY),color)
                plot.line(low,CGPoint(x:x,y:rect.maxY),color)
                if type == .hollowCandles && c.isBullish { plot.stroke(Path(rect),with:.color(color)) }
                else { plot.fill(Path(rect),with:.color(color)) }
            }
            previous = end
            if ratio > 0 {
                plot.line(CGPoint(x:x,y:f.bottom),CGPoint(x:x,y:f.bottom*(1-0.11*ratio)),color.opacity(0.3),w)
            }
        }
        for out in outputs {
            let layer = out.isOverlay ? plot : g
            for level in out.horizontalLevels {
                let y = f.y(level.price)
                layer.line(CGPoint(x:0,y:y),CGPoint(x:f.width,y:y),Color(hex:level.colorHex),1,dash:[4,4])
                layer.note(level.label,x:4,y:y-6)
            }
            let peak = out.volumeBins.map(\.totalVolume).max() ?? 0
            for bin in out.volumeBins where peak > 0 {
                let y = f.y(bin.priceLevel)
                layer.line(CGPoint(x:f.width,y:y),CGPoint(x:f.width*(1-0.3*bin.totalVolume/peak),y:y),.indigo.opacity(0.45),5)
            }
            var visible: [[IndicatorSeriesPoint]] = []
            for name in out.series.keys.sorted() {
                guard let points = out.series[name] else { continue }
                var a = 0, b = points.count
                while a < b {
                    let m = (a+b)/2
                    if points[m].time < first.timestamp.timeIntervalSince1970 { a = m+1 } else { b = m }
                }
                visible.append(Array(points[a...].prefix { $0.time <= last.timestamp.timeIntervalSince1970 }))
            }
            let values = visible.joined().map(\.value)
            let minV = values.min() ?? 0, range = max(1e-12,(values.max() ?? 1) - minV)
            for (j,line) in visible.enumerated() {
                var path = Path()
                for (k,p) in line.enumerated() {
                    let y = out.isOverlay ? f.y(p.value) : f.height - 6 - (p.value-minV)/range * max(1,f.height-f.bottom-17)
                    let pt = CGPoint(x:f.x(f.index(p.time)),y:y)
                    if k == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
                }
                layer.stroke(path,with:.color(Color(hex:j == 0 ? out.colorHex : out.secondaryColorHex)),lineWidth:out.lineWidth)
            }
        }
        for (i,finding) in findings.prefix(5).enumerated() {
            let idx = f.index(finding.time.timeIntervalSince1970)
            guard f.rows.indices.contains(idx) else { continue }
            let x = f.x(idx), y = f.y(finding.price)
            plot.fill(Path(ellipseIn:CGRect(x:x-3,y:y-3,width:6,height:6)),with:.color(.orange))
            plot.note(finding.title,x:min(f.width-6,max(6,x)),y:y-10-Double(i%3)*12,color:.orange,
                      anchor:x > f.width/2 ? .trailing : .leading)
        }
        let names = outputs.filter { !$0.isOverlay }.map(\.label).joined(separator:" · ")
        if !names.isEmpty { g.note(names,x:6,y:f.bottom+7) }
        g.note(first.timestamp.formatted(date:.abbreviated,time:.shortened),x:4,y:f.height+11)
        if f.width > 245 { g.note(last.timestamp.formatted(date:.abbreviated,time:.shortened),x:f.width,y:f.height+11,anchor:.trailing) }
        if let date = view.cursor {
            let i = f.index(date.timeIntervalSince1970)
            if f.rows.indices.contains(i) {
                let c = f.rows[i], x = f.x(i), y = f.y(c.close)
                g.line(CGPoint(x:x,y:0),CGPoint(x:x,y:f.height),.secondary,1,dash:[3,3])
                g.line(CGPoint(x:0,y:y),CGPoint(x:f.width,y:y),.secondary,1,dash:[3,3])
                let label = c.timestamp.formatted(date:.abbreviated,time:.shortened) + "  " + PriceFormatter.format(c.close,precision:precision)
                g.note(label,x:6,y:14,color:.primary)
            }
        }
    }
}
