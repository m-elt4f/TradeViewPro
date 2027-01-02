import SwiftUI

struct Viewport: Equatable {
    var bars = 68.0
    var offset = 0.0
    var right: Date?
    var projection = false
    var cursorPrice: Double?
    struct ScalePin:Equatable {
        let middle,unscaledSpan,base:Double
        let mode:String
    }
    var pin:ScalePin?
    var detached:Bool { right != nil }
    mutating func preserveScale(_ frame:ChartFrame,vertical:Double) {
        guard offset < 0 else { pin = nil; return }
        if pin == nil || pin?.mode != frame.scale {
            pin = ScalePin(middle:frame.low+frame.span/2,unscaledSpan:frame.span*vertical,base:frame.base,mode:frame.scale)
        }
    }

    func position(_ data: [Candle]) -> Double {
        guard let right, !data.isEmpty else { return offset }
        if offset < 0 {
            if data.last?.timestamp == right { return offset }
            let i = ChartFrame.lowerBound(data,right.timeIntervalSince1970)
            return offset + Double(data.count-1-min(i,data.count-1))
        }
        let hint = data.count-1-Int(offset)
        if hint >= 0 && data[hint].timestamp == right { return offset }
        let i = ChartFrame.lowerBound(data,right.timeIntervalSince1970)
        return max(0,Double(data.count-1-i) + offset.truncatingRemainder(dividingBy:1))
    }

    mutating func pan(_ proposed: Double, data: [Candle]) {
        guard proposed.isFinite else { return }
        offset = min(max(0,Double(data.count)-bars),max(-max(320,4*bars),proposed))
        right = offset > 0 && !data.isEmpty ? data[data.count-1-Int(offset)].timestamp : (offset < 0 ? data.last?.timestamp:nil)
        if offset >= 0 { pin = nil }
        cursor = nil
    }

    mutating func zoom(_ factor: Double, from start: Double, to end: Double, data: [Candle]) {
        let old = min(bars,Double(data.count))
        let anchor = position(data) + old*(1-start)
        bars = max(8,min(1600,Double(data.count),old/max(0.01,factor)))
        pan(anchor-bars*(1-end),data:data)
    }
    var vertical = 1.0
    var cursor: Date?
}

// Maps an empty slot to time only. No OHLC or indicator values enter this cache.
final class PlanningClock {
    let start,step:Double
    let tf:Timeframe
    let market:MarketSymbol
    let group:Int
    private let cash:Bool
    private let calendar:Calendar
    private let lock = NSLock()
    private var stamps:[Double]
    private var close = 0.0
    init(_ date:Date,_ tf:Timeframe,_ market:MarketSymbol,_ group:Int = 1) {
        self.market = market
        self.tf = tf
        self.group = max(1,group)
        step = tf.seconds*Double(max(1,group))
        start = date.timeIntervalSince1970
        stamps = [date.timeIntervalSince1970]
        let regular = ["NASDAQ","NYSE","INDEX"].contains(market.exchange) && !market.streams && !market.daily
        cash = regular && tf.seconds <= 86400
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = regular && tf != .d1 ? TimeZone(identifier:"America/New_York")! : TimeZone(secondsFromGMT:0)!
        calendar = cal
    }
    private func append() {
        let previous = stamps.last!
        var next = previous+step
        if tf == .M1 {
            next = calendar.date(byAdding:.month,value:group*stamps.count,to:Date(timeIntervalSince1970:start))?.timeIntervalSince1970 ?? next
        } else if tf == .d1 {
            var day = Date(timeIntervalSince1970:previous)
            for _ in 0..<group {
                repeat {
                    day.addTimeInterval(86400)
                    let c = calendar.dateComponents([.year,.month,.day],from:day)
                    let key = (c.year ?? 0)*10000+(c.month ?? 0)*100+(c.day ?? 0)
                    if !calendar.isDateInWeekend(day) && !MarketDay.holidays.contains(key) { break }
                } while true
            }
            next = day.timeIntervalSince1970
        } else if next >= close {
            let session = MarketDay.session(market,Date(timeIntervalSince1970:previous))
            if session.open == true,let end = session.next {
                close = end.timeIntervalSince1970
                if next >= close {
                    next = MarketDay.session(market,end).next?.timeIntervalSince1970 ?? next
                }
            } else if let open = session.next { next = open.timeIntervalSince1970 }
        }
        stamps.append(max(previous+1,next))
    }
    func time(_ slot:Double) -> Double {
        guard cash || tf == .M1 else { return start+slot*step }
        lock.lock(); defer { lock.unlock() }
        let i = Int(min(10000,max(0,floor(slot))))
        while stamps.count <= i+1 { append() }
        return stamps[i]+(slot-Double(i))*(stamps[i+1]-stamps[i])
    }
    func index(_ seconds:Double) -> Double {
        guard cash || tf == .M1 else { return (seconds-start)/step }
        lock.lock(); defer { lock.unlock() }
        while stamps.last! < seconds && stamps.count < 10002 { append() }
        if stamps.count == 1 { append() }
        var lo = 0, hi = stamps.count-1
        while hi-lo > 1 {
            let m = (lo+hi)/2
            if stamps[m] < seconds { lo = m } else { hi = m }
        }
        return Double(lo)+(seconds-stamps[lo])/(stamps[hi]-stamps[lo])
    }
}

struct ChartFrame {
    let data: [Candle]
    let origin: Double
    let rows: ArraySlice<Candle>
    let width, height, dx, bottom: CGFloat
    let low, span, base: Double
    let scale: String
    var interval:Timeframe?
    var timeline:PlanningClock?
    var volumeScale:Double?
    var axisPrecision:Int?
    var labels: ChartLabels?
    var light = false
    private var cachedStudies: StudyCache?
    var analysis: StudyCache {
        get { cachedStudies ?? StudyCache() }
        set { cachedStudies = newValue }
    }
    var synthetic = false

    init(_ data: [Candle], _ view: Viewport, _ size: CGSize, _ mode: String, oscillator: Bool, levels:[Double] = []) {
        self.data = data
        let visible = min(Double(data.count),max(1,view.bars))
        let edge = Double(data.count) - min(max(0,Double(data.count)-visible),view.position(data))
        origin = max(0,edge-visible)
        let slice = data[min(data.count,Int(origin))..<min(data.count,Int(ceil(edge)))]
        rows = slice
        width = max(1, size.width - (size.width > 240 ? 70 : 6))
        height = max(1, size.height - 22)
        bottom = max(4, height * (oscillator ? 0.74 : 1))
        dx = width * (view.projection ? 0.74 : 1) / max(1,visible)
        let reference = slice.isEmpty && view.pin == nil ? data.suffix(Int(ceil(visible))) : slice
        var minP = reference.first?.low ?? 0, maxP = reference.first?.high ?? 1
        reference.withUnsafeBufferPointer { buffer in
            var index = 1
            while index < buffer.count {
                let candle = buffer[index]
                if candle.low < minP { minP = candle.low }
                if candle.high > maxP { maxP = candle.high }
                index += 1
            }
        }
        for level in levels where level.isFinite { minP = min(minP,level); maxP = max(maxP,level) }
        let useLog = mode == "Log" && (minP > 0 || (slice.isEmpty && view.pin?.mode == "Log"))
        scale = useLog ? "Log" : (mode == "Log" ? "Linear" : mode)
        let a = useLog ? log(minP) : minP
        let b = useLog ? log(maxP) : maxP
        if let pin = view.pin, pin.mode == scale,edge >= Double(data.count) {
            base = pin.base
            span = pin.unscaledSpan/view.vertical
            low = pin.middle-span/2
            return
        }
        base = reference.first?.open ?? 1
        let range = max(b-a, abs(a)*0.0001, 0.00000001) * 1.22 / view.vertical
        span = range
        low = (a+b-range)/2
    }

    func x(_ index: Int) -> CGFloat { (Double(index) - origin + 0.5) * dx }
    func y(_ price: Double) -> CGFloat {
        let value = scale == "Log" ? log(max(1e-20,price)) : price
        return bottom * (1 - (value - low)/span)
    }
    func price(_ y: CGFloat) -> Double {
        let value = low + (1-y/bottom) * span
        return scale == "Log" ? exp(value) : value
    }
    static func lowerBound(_ data: [Candle], _ time: Double) -> Int {
        var a = 0, b = data.count
        while a < b {
            let m = (a+b)/2
            if data[m].timestamp.timeIntervalSince1970 < time { a = m+1 } else { b = m }
        }
        return a
    }
    func index(_ time: Double) -> Int { Self.lowerBound(data,time) }
    func coordinate(_ time: Double) -> Double {
        if let timeline,time > timeline.start { return Double(data.count-1)+timeline.index(time) }
        guard data.count >= 2 else { return 0 }
        let b = max(1,min(data.count-1,index(time)))
        let left = data[b-1].timestamp.timeIntervalSince1970
        let seconds = max(0.001,data[b].timestamp.timeIntervalSince1970-left)
        return Double(b-1)+(time-left)/seconds
    }
    func timestamp(_ coordinate: Double) -> Double {
        if let timeline,coordinate > Double(data.count-1) { return timeline.time(coordinate-Double(data.count-1)) }
        guard data.count >= 2 else { return data.first?.timestamp.timeIntervalSince1970 ?? 0 }
        let i = min(data.count-2,max(0,Int(floor(coordinate))))
        let a = data[i].timestamp
        return a.timeIntervalSince1970 + data[i+1].timestamp.timeIntervalSince(a)*(coordinate-Double(i))
    }
    func anchor(_ p: CGPoint, magnet: Bool) -> DrawingAnchor {
        let coordinate = origin+p.x/dx-0.5
        let i = Int(floor(coordinate+0.5))
        var time = timestamp(coordinate)
        var amount = price(min(bottom,max(0,p.y)))
        if magnet,rows.indices.contains(i) {
            let c = data[i]
            time = c.timestamp.timeIntervalSince1970
            amount = [c.open,c.close,c.low,c.high].min { abs($0-amount) < abs($1-amount) } ?? amount
        }
        return DrawingAnchor(time:time,price:amount,normalizedX:p.x/width,normalizedY:p.y/bottom)
    }
    func point(_ a: DrawingAnchor) -> CGPoint { CGPoint(x:(coordinate(a.time)-origin+0.5)*dx,y:y(a.price)) }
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

// Keep one array snapshot alive. Swift array copy-on-write invalidates the identity on a tick.
private final class ChartGeometry {
    private var clock:PlanningClock?
    func timeline(_ last:Date,_ tf:Timeframe,_ market:MarketSymbol,_ group:Int) -> PlanningClock {
        if let clock,clock.start == last.timeIntervalSince1970,clock.tf == tf,clock.market.id == market.id,clock.group == group { return clock }
        let next = PlanningClock(last,tf,market,group)
        clock = next
        return next
    }
    private var cached:ChartFrame?
    private var viewport = Viewport()
    private var extent = CGSize.zero
    private var mode = ""
    private var oscillator = false
    private var pins:[Double] = []
    func frame(_ data:[Candle],_ view:Viewport,_ size:CGSize,_ scale:String,oscillator:Bool,levels:[Double]) -> ChartFrame {
        var v = view
        v.cursor = nil
        v.cursorPrice = nil
        if let existing = cached,v == viewport,extent == size,mode == scale,self.oscillator == oscillator,
           levels == pins,existing.data.count == data.count {
            let same = existing.data.withUnsafeBufferPointer { stored in
                data.withUnsafeBufferPointer { current in current.baseAddress == stored.baseAddress }
            }
            if same { return existing }
        }
        let result = ChartFrame(data,v,size,scale,oscillator:oscillator,levels:levels)
        cached = result
        viewport = v
        extent = size
        mode = scale
        self.oscillator = oscillator
        pins = levels
        return result
    }
}

struct NativeChart: View {
    @Environment(AppEnvironment.self) var env
    @Environment(\.colorScheme) private var appearance
    let data: [Candle]
    let outputs: [IndicatorOutput]
    let type: ChartType
    let precision: Int
    @Binding var view: Viewport
    var editable = false
    var snapSource = true
    var levels:[Double] = []
    var findings: [Finding] = []
    var paneInterval:Timeframe?
    var paneSymbol:MarketSymbol?
    var group = 1
    private var planning:Bool { editable || paneInterval != nil }
    @State private var geometry = ChartGeometry()
    @State private var analysis = StudyCache()
    @State private var start: Viewport?
    @State private var moving: Int?
    @State private var draft: [DrawingAnchor] = []
    @State private var original: DrawingObject?
    @State private var working: DrawingObject?
    @State private var preview: DrawingAnchor?
    @State private var touch = CGPoint.zero
    @State private var axis = false
    @State private var drawingStroke = false
    @AppStorage("chart.scale") private var scale = "Linear"
    @AppStorage("chart.up") private var up = "#13BB94"
    @AppStorage("chart.down") private var down = "#F43F5E"
    @AppStorage(CandlePreference.key) private var fullCandle = CandlePreference.defaultFull
    @AppStorage("drawing.wicks") private var wickSnap = true
    @AppStorage("drawing.snap") private var magnet = false

    var body: some View {
        GeometryReader { geo in
            let drawings = editable ? env.drawings.filter { $0.symbolID == env.selectedSymbol.id && $0.hidden != true } : []
            let positionAxis = drawings.contains { $0.isPosition } || (editable && (env.activeDrawingTool == .longPosition || env.activeDrawingTool == .shortPosition))
            let frame = chartFrame(geo.size,positionAxis:positionAxis)
            let selected = editable ? env.selectedDrawingID : nil
            let prices = PriceLayer(f:frame,outputs:outputs,type:type,precision:precision,findings:findings,up:up,down:down)
            ZStack {
                if positionAxis {
                    Canvas { g,_ in
                        guard !frame.data.isEmpty else { return }
                        g.clip(to:Path(CGRect(x:0,y:0,width:frame.width,height:frame.bottom)))
                        for item in drawings where item.isPosition {
                            g.positionWash(working?.id == item.id ? working ?? item:item,in:frame)
                        }
                    }.allowsHitTesting(false)
                }
                prices
                    .equatable()
                Canvas { context, _ in
                var frame = frame
                guard !frame.data.isEmpty else { return }
                frame.labels = ChartLabels()
                var pending: DrawingObject?
                var dot: CGPoint?
                if editable, let tool = env.activeDrawingTool {
                    var anchors = draft
                    if let preview { anchors.append(preview) }
                    if anchors.count > 1 {
                        let kind: DrawingToolType = anchors.count < tool.requiredAnchorCount ? .trendLine : tool
                        pending = make(kind,anchors)
                    } else if let first = anchors.first {
                        dot = frame.point(first)
                        if tool.requiredAnchorCount == 1 { pending = make(tool,anchors) }
                    }
                }
                let active = working
                func inks(_ context: GraphicsContext, underpainted:Bool = false) {
                    var layer = context
                    layer.clip(to:Path(CGRect(x:0,y:0,width:frame.width,height:frame.bottom)))
                    for item in drawings {
                        let actual = active?.id == item.id ? active ?? item : item
                        layer.paint(actual,in:frame,selected:item.id == selected,underpainted:underpainted)
                    }
                    if let p = dot {
                        layer.fill(Path(ellipseIn:CGRect(x:p.x-5,y:p.y-5,width:10,height:10)),with:.color(.cyan))
                    }
                    if let pending { layer.paint(pending,in:frame,selected:true) }
                }
                inks(context,underpainted:true)
                for value in levels {
                    let y = frame.y(value)
                    guard y >= 0,y <= frame.bottom else { continue }
                    context.line(CGPoint(x:0,y:y),CGPoint(x:frame.width,y:y),.orange,1.6,dash:[5,3])
                    frame.labels?.add(Study.price(value),CGPoint(x:frame.width,y:y),.orange,2)
                }
                prices.annotate(frame)
                drawCursor(&context,frame)
                frame.labels?.paint(context,frame)
                if positionAxis { frame.labels?.paintAxis(context,frame,precision:precision) }
                if let p = focusPoint(frame),frame.width > 98,frame.bottom > 70 {
                    let side = min(114,frame.width*0.47,frame.bottom-12)
                    let box = CGRect(x:p.x > frame.width/2 ? 6 : frame.width-side-6,y:6,width:side,height:side)
                    let lens = Path(roundedRect:box,cornerRadius:18)
                    var glass = context
                    glass.clip(to:lens)
                    glass.fill(lens,with:.color(Color(uiColor:.systemBackground)))
                    glass.translateBy(x:box.midX,y:box.midY)
                    glass.scaleBy(x:2.3,y:2.3)
                    glass.translateBy(x:-p.x,y:-p.y)
                    prices.render(&glass,frame,lensX:p.x,half:side/4.6)
                    frame.labels = nil
                    inks(glass)
                    glass.line(CGPoint(x:p.x-28,y:p.y),CGPoint(x:p.x+28,y:p.y),.cyan,0.55,dash:[2,2])
                    glass.line(CGPoint(x:p.x,y:p.y-28),CGPoint(x:p.x,y:p.y+28),.cyan,0.55,dash:[2,2])
                    context.stroke(lens,with:.color(.cyan.opacity(0.85)),lineWidth:1.5)
                }
                }
            }
            .overlay {
                #if DEBUG && targetEnvironment(simulator)
                if editable && ChartCadence.enabled {
                    ChartCadence().frame(width:2,height:2).allowsHitTesting(false)
                }
                #endif
                if focusPoint(frame) != nil {
                    Color.clear.accessibilityElement().accessibilityIdentifier("drawing.loupe").allowsHitTesting(false)
                }
            }
            .overlay { ChartTouch(drawing:editable && env.activeDrawingTool != nil) { handle($0,frame) } }
            .overlay(alignment:.topLeading) {
                if editable && (view.projection || env.activeDrawingTool?.scenario == true || drawings.contains(where:{ $0.type.scenario })) && view.cursor == nil {
                    Button(view.projection ? "Exit scenario space":"Add scenario space") { view.projection.toggle() }
                        .font(.caption2).buttonStyle(.bordered).padding(4)
                }
            }
            .overlay(alignment:.bottomTrailing) {
                if planning && view.detached && view.cursor == nil && !data.isEmpty {
                    Button {
                        view.pan(0,data:data)
                    } label: {
                        Image(systemName:"forward.end.fill").font(Desk.action)
                            .padding(7).background(.background.opacity(0.9),in:Circle())
                            .frame(width:44,height:44).contentShape(Rectangle())
                    }.padding(.trailing,68).padding(.bottom,18)
                        .accessibilityLabel("Jump to latest candle").accessibilityIdentifier("chart.latest")
                }
            }
            .onChange(of: env.activeDrawingTool) { draft = []; clearGesture() }
            .onChange(of: geo.size) { clearGesture() }
            .sensoryFeedback(.selection, trigger: view.cursor)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("chart.plot")
            .accessibilityLabel("Price chart")
            .accessibilityValue(view.cursor != nil ? "Inspecting candle" : (frame.rows.last.map { PriceFormatter.format($0.close,precision:precision) } ?? (data.isEmpty ? "No data":"Future space")))
        }
        .clipped()
    }

    private func chartFrame(_ size: CGSize,positionAxis:Bool) -> ChartFrame {
        var frame = geometry.frame(data,view,size,scale,oscillator:outputs.contains { !$0.isOverlay },levels:levels)
        if editable {
            frame.interval = snapSource ? env.timeframe:nil
            frame.axisPrecision = positionAxis ? precision:nil
        }
        if planning,let last = data.last,group > 0 {
            frame.timeline = geometry.timeline(last.timestamp,paneInterval ?? env.timeframe,paneSymbol ?? env.selectedSymbol,group)
        }
        if type == .volume { frame.volumeScale = frame.rows.reduce(0.0) { max($0,$1.volume) } }
        frame.light = appearance == .light
        frame.analysis = analysis
        frame.synthetic = [.heikinAshi,.renko,.range,.kagi,.pointFigure].contains(type)
        return frame
    }

    private func make(_ type: DrawingToolType,_ anchors: [DrawingAnchor]) -> DrawingObject {
        DrawingObject(symbolID:env.selectedSymbol.id,type:type,anchors:anchors,
                      colorHex:env.penColor,lineWidth:env.penWidth,opacity:env.penOpacity,
                      text:env.penText,inkStyle:env.penStyle)
    }

    private func focusPoint(_ f:ChartFrame) -> CGPoint? {
        guard start != nil else { return nil }
        if let i = moving,let item = working ?? original,item.anchors.indices.contains(i) { return item.handles(in:f)[i] }
        return (preview ?? (drawingStroke ? draft.last:nil)).map(f.point)
    }

    private func clearGesture() {
        if drawingStroke { draft = [] }
        drawingStroke = false; start = nil; moving = nil; original = nil; working = nil; preview = nil
    }

    private func hit(_ p: CGPoint,_ f: ChartFrame) -> DrawingObject? {
        guard editable else { return nil }
        if let selected = env.selectedDrawingID,let current = env.drawings.first(where:{ $0.id == selected }),
           current.symbolID == env.selectedSymbol.id,current.hidden != true,current.hit(p,frame:f) { return current }
        return env.drawings.reversed().first {
            $0.symbolID == env.selectedSymbol.id && $0.hidden != true && $0.hit(p,frame:f)
        }
    }

    private func place(_ tool: DrawingToolType,_ p: CGPoint,_ f: ChartFrame) {
        if !tool.free { draft.append(f.anchor(p,magnet:magnet)) }
        guard draft.count >= tool.requiredAnchorCount else { return }
        var object = make(tool,draft)
        if object.isPosition,object.anchors.count == 3 {
            let end = abs(draft[1].time-draft[0].time) > abs(draft[2].time-draft[0].time) ? draft[1].time:draft[2].time
            object.anchors[1].time = end
            object.anchors[2].time = end
            let unit = pow(10.0,Double(precision))
            for i in 1...2 { object.anchors[i].price = (draft[i].price*unit).rounded()/unit }
        }
        // Accept either order when the two taps straddle entry.
        if object.isPosition,object.anchors.count == 3,PositionPlan(object) == nil {
            var reversed = object
            reversed.anchors.swapAt(1,2)
            if PositionPlan(reversed) != nil { object = reversed }
        }
        env.editDrawings { $0.append(object) }
        env.selectDrawing(object)
        draft = []
    }

    private func handle(_ action: ChartInput,_ f: ChartFrame) -> Bool {
        guard !f.data.isEmpty else { clearGesture(); return false }
        let tool = editable ? env.activeDrawingTool : nil
        switch action {
        case .cancel: clearGesture()
        case .reset: clearGesture(); draft = []; view = Viewport()
        case .hold(let p):
            if tool == nil {
                guard editable,let item = env.drawings.first(where:{
                    $0.id == env.selectedDrawingID && !$0.isLocked && $0.hidden != true
                }),item.handles(in:f).enumerated().contains(where:{ i,handle in
                    (!item.type.free || i == 0 || i == item.anchors.count-1) && distance(handle,p) < 26
                }) else { return false }
            }
            _ = handle(.start(p),f)
            if tool != nil && draft.isEmpty { preview = f.anchor(p,magnet:magnet) }
            return true
        case .inspect(let p):
            if tool == nil {
                let i = min(planning ? Int.max:data.count-1,max(0,Int(f.origin+min(p.x,f.width-0.01)/f.dx)))
                view.cursor = Date(timeIntervalSince1970:f.timestamp(Double(i)))
                view.cursorPrice = f.price(min(f.bottom,max(0,p.y)))
            }
        case .tap(let p):
            view.cursor = nil
            guard p.x <= f.width, p.y <= f.bottom else {
                if editable { env.selectedDrawingID = nil }
                return false
            }
            if let tool {
                if wickSnap,snapSource,draft.isEmpty,let pair = f.candleRange(at:p,tool:tool,tf:env.timeframe,full:fullCandle) {
                    var object = make(tool,pair)
                    object.candleInterval = env.timeframe
                    env.editDrawings { $0.append(object) }
                    env.selectDrawing(object)
                } else if !tool.free { place(tool,p,f) }
            } else if let item = hit(p,f) { env.selectDrawing(item) }
            else if editable { env.selectedDrawingID = nil }
        case .zoom(let p,let factor):
            if start == nil { start = view; touch = p }
            if var v = start {
                v.zoom(factor,from:min(1,max(0,touch.x/(f.width*(v.projection ? 0.74:1)))),to:min(1,max(0,p.x/(f.width*(v.projection ? 0.74:1)))),data:data)
                if !planning && v.offset < 0 { v.pan(0,data:data) }
                v.preserveScale(f,vertical:view.vertical)
                view = v
            }
        case .coast(let delta):
            let old = view.position(data)
            scroll(old+delta/f.dx,f)
            return abs(view.offset-old) > 0.00001
        case .start(let p):
            touch = p; start = view; axis = p.x > f.width
            view.cursor = nil
            if axis { return false }
            if let tool {
                if tool.free || (draft.isEmpty && tool.requiredAnchorCount >= 2) {
                    drawingStroke = true
                    draft = [f.anchor(p,magnet:magnet && !tool.free)]
                }
                return false
            }
            if editable, let selected = env.drawings.first(where:{
                $0.id == env.selectedDrawingID && $0.hidden != true && !$0.isLocked && $0.symbolID == env.selectedSymbol.id
            }) {
                let handles = selected.handles(in:f)
                var closest = 26.0
                for i in selected.anchors.indices where !selected.type.free || i == 0 || i == selected.anchors.count-1 {
                    let d = distance(handles[i],p)
                    if d < closest { moving = i; closest = d }
                }
                if moving != nil { original = selected; return false }
            }
            if let item = hit(p,f), !item.isLocked {
                original = item; env.selectDrawing(item)
                return false
            }
            return true
        case .move(let p), .finish(let p):
            guard let initial = start else { return false }
            let end: Bool
            if case .finish = action { end = true } else { end = false }
            defer { if end { clearGesture() } }
            if axis {
                view.vertical = max(0.25,min(6,initial.vertical * exp((touch.y-p.y)/150)))
            } else if let tool {
                let clamped = CGPoint(x:min(f.width,max(0,p.x)),y:min(f.bottom,max(0,p.y)))
                if tool.free {
                    if let last = draft.last, distance(f.point(last),clamped) > 2 { draft.append(f.anchor(clamped,magnet:false)) }
                } else { preview = f.anchor(clamped,magnet:magnet) }
                if end {
                    place(tool,clamped,f)
                    if !tool.free { drawingStroke = false }
                }
            } else if var item = original {
                if hypot(p.x-touch.x,p.y-touch.y) < 0.5 { working = nil; return false }
                item.releaseCandle(in:f)
                if let moving {
                    let base = f.point(item.anchors[moving])
                    let position = CGPoint(x:base.x+p.x-touch.x,y:base.y+p.y-touch.y)
                    var next = f.anchor(position,magnet:magnet)
                    if item.isPosition && !magnet {
                        let unit = pow(10.0,Double(precision))
                        next.price = (next.price*unit).rounded()/unit
                    }
                    guard item.setHandle(moving,to:next,tick:pow(10.0,-Double(precision))) else {
                        if end,let valid = working {
                            env.editDrawings { items in
                                if let i = items.firstIndex(where:{ $0.id == valid.id && !$0.isLocked }) { items[i] = valid }
                            }
                        }
                        return false
                    }
                    if item.isPosition && moving != 0 { item.anchors[moving == 1 ? 2:1].time = next.time }
                } else {
                    item.anchors = item.translated(dx:p.x-touch.x,dy:p.y-touch.y,frame:f)
                }
                if end {
                    item.updatedAt = Date()
                    env.editDrawings { items in
                        if let i = items.firstIndex(where:{ $0.id == item.id && !$0.isLocked }) { items[i] = item }
                    }
                } else { working = item }
            } else {
                scroll(initial.position(data)+(p.x-touch.x)/f.dx,f)
            }
        }
        return false
    }

    private func scroll(_ value:Double,_ f:ChartFrame) {
        var next = view
        next.pan(planning ? value:max(0,value),data:data)
        next.preserveScale(f,vertical:view.vertical)
        if next != view { view = next }
    }

    private func distance(_ p: CGPoint, _ q: CGPoint) -> Double { hypot(p.x-q.x,p.y-q.y) }

    private func drawCursor(_ g: inout GraphicsContext,_ f: ChartFrame) {
        if let date = view.cursor {
            if let last = f.data.last,date > last.timestamp,let value = view.cursorPrice {
                let x = (f.coordinate(date.timeIntervalSince1970)-f.origin+0.5)*f.dx
                let y = f.y(value)
                guard x >= 0,x <= f.width else { return }
                g.line(CGPoint(x:x,y:0),CGPoint(x:x,y:f.height),.secondary,1,dash:[3,3])
                g.line(CGPoint(x:0,y:y),CGPoint(x:f.width,y:y),.secondary,1,dash:[3,3])
                let stamp = date.formatted(date:.abbreviated,time:.standard)
                f.labels?.add(stamp+" · "+PriceFormatter.format(value,precision:precision),CGPoint(x:x,y:y),.cyan,3)
                return
            }
            let i = f.index(date.timeIntervalSince1970)
            if f.rows.indices.contains(i) {
                let c = f.rows[i], x = f.x(i), y = f.y(view.cursorPrice ?? c.close)
                g.line(CGPoint(x:x,y:0),CGPoint(x:x,y:f.height),.secondary,1,dash:[3,3])
                g.line(CGPoint(x:0,y:y),CGPoint(x:f.width,y:y),.secondary,1,dash:[3,3])
                if f.width > 185 {
                    let values = [c.open,c.high,c.low,c.close].map { PriceFormatter.format($0,precision:precision) }
                    let stamp = c.timestamp.formatted(date:.abbreviated,time:.standard)
                    let price = PriceFormatter.format(view.cursorPrice ?? c.close,precision:precision)
                    let top: CGFloat = y < 68 ? max(0,f.bottom-56) : 0
                    f.labels?.reserve(CGRect(x:0,y:top,width:f.width,height:54))
                    g.fill(Path(roundedRect:CGRect(x:3,y:top,width:f.width-6,height:54),cornerRadius:9),with:.color(.black.opacity(0.8)))
                    g.note(stamp+" · "+price,x:10,y:top+10,color:.white)
                    g.note("O "+values[0]+"   H "+values[1],x:10,y:top+27,color:.white)
                    g.note("L "+values[2]+"   C "+values[3],x:10,y:top+43,color:.white)
                }
            }
        }
    }
}

/// Keep the price canvas intact during pointer, crosshair and drawing-only changes.
struct PriceLayer: View, Equatable {
    let f: ChartFrame
    let outputs: [IndicatorOutput]
    let type: ChartType
    let precision: Int
    let findings: [Finding]
    let up, down: String

    static func == (a: Self,b: Self) -> Bool {
        func sameBuffer<T>(_ l: [T],_ r: [T]) -> Bool {
            l.count == r.count && l.withUnsafeBufferPointer { x in
                r.withUnsafeBufferPointer { y in x.baseAddress == y.baseAddress }
            }
        }
        let x = a.f, y = b.f
        if x.rows.isEmpty && y.rows.isEmpty && !x.data.isEmpty && !y.data.isEmpty &&
            x.timeline === y.timeline && x.timeline != nil && x.data.count == y.data.count &&
            x.origin == y.origin && x.dx == y.dx && x.bottom == y.bottom && x.width == y.width &&
            x.height == y.height && x.low == y.low && x.span == y.span && x.scale == y.scale &&
            x.base == y.base && x.axisPrecision == y.axisPrecision && x.light == y.light && a.precision == b.precision {
            // Ticks behind a blank planning window cannot affect its grid.
            return true
        }
        return x.origin == y.origin && x.dx == y.dx && x.bottom == y.bottom &&
            x.width == y.width && x.height == y.height && x.low == y.low && x.span == y.span &&
            x.timeline === y.timeline && x.scale == y.scale && x.axisPrecision == y.axisPrecision && x.light == y.light && a.up == b.up && a.down == b.down && a.type == b.type &&
            a.precision == b.precision && sameBuffer(x.data,y.data) &&
            sameBuffer(a.outputs,b.outputs) && sameBuffer(a.findings,b.findings)
    }

    var body: some View {
        Canvas { context,_ in render(&context,f) }
    }

    func annotate(_ f:ChartFrame) {
        guard let first = f.rows.first,let last = f.rows.last else { return }
        for out in outputs {
            for level in out.horizontalLevels {
                f.labels?.add(level.label,CGPoint(x:2,y:f.y(level.price)),Color(hex:level.colorHex),1)
            }
            for name in ["BUY","SELL"] {
                guard let points = out.series[name] else { continue }
                var lo = 0,hi = points.count
                while lo < hi {
                    let mid = (lo+hi)/2
                    if points[mid].time <= last.timestamp.timeIntervalSince1970 { lo = mid+1 } else { hi = mid }
                }
                for p in points[..<lo].reversed().prefix(32) {
                    if p.time < first.timestamp.timeIntervalSince1970 { break }
                    let i = f.index(p.time)
                    if f.rows.indices.contains(i),f.data[i].timestamp.timeIntervalSince1970 == p.time {
                        f.labels?.add(name,CGPoint(x:f.x(i),y:f.y(p.value)),name == "BUY" ? .green:.red,1)
                    }
                }
            }
        }
        for finding in findings.prefix(5) {
            let i = f.index(finding.time.timeIntervalSince1970)
            if f.rows.indices.contains(i) { f.labels?.add(finding.title,CGPoint(x:f.x(i),y:f.y(finding.price)),.orange,0) }
        }
    }

    func render(_ g: inout GraphicsContext, _ f: ChartFrame,lensX:CGFloat? = nil,half:CGFloat = 0) {
        guard !f.data.isEmpty else { return }
        let green = Color(hex:up), red = Color(hex:down)
        let grid = Color.secondary.opacity(0.16)
        if lensX == nil && f.axisPrecision == nil { ChartLabels.gridNotes(g,f,precision:precision,occupied:[]) }
        let divisions = max(1,Int(f.bottom/58))
        for i in 0...divisions {
            let y = max(8,min(f.bottom-8,f.bottom * Double(i)/Double(divisions)))
            g.line(CGPoint(x:0,y:y), CGPoint(x:f.width,y:y), grid)
        }
        let future = f.x(f.data.count) < f.width
        if future && lensX == nil {
            let left = max(0,Int(ceil(f.origin-0.5)))
            let right = max(left,Int(floor(f.origin+f.width/f.dx-0.5)))
            let segments = max(1,Int(f.width/74))
            for j in 0...segments {
                let i = left+(right-left)*j/segments
                let x = f.x(i)
                g.line(CGPoint(x:x,y:0),CGPoint(x:x,y:f.height),grid)
                if j == 0 || (j == segments && f.width > 294) {
                    let date = Date(timeIntervalSince1970:f.timestamp(Double(i)))
                    let stamp = date.formatted(date:.abbreviated,time:f.timeline?.tf == .s1 ? .standard:.shortened)
                    g.note(stamp,x:j == 0 ? 4:f.width,y:f.height+11,anchor:j == 0 ? .leading:.trailing)
                }
            }
        }
        guard let first = f.rows.first,let last = f.rows.last else { return }
        let maxVolume = f.volumeScale ?? f.rows.reduce(0.0) { max($0,$1.volume) }
        var plot = g
        plot.clip(to:Path(CGRect(x:0,y:0,width:f.width,height:f.bottom)))
        var rising = Path(), falling = Path(), positive = Path(), negative = Path()
        var previous: CGPoint?
        var indices = f.rows.indices
        if let lensX, f.dx > 0 {
            let center = f.origin+lensX/f.dx-0.5
            let radius = half/f.dx+2
            indices = indices.clamped(to:Int(ceil(center-radius))..<(Int(floor(center+radius))+1))
        }
        for i in indices {
            let c = f.rows[i], x = f.x(i), y = f.y(c.close), o = f.y(c.open)
            let color = c.isBullish ? green : red
            let ratio = maxVolume > 0 ? c.volume/maxVolume : 0
            let w = f.candleWidth(c)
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
            case .candlestick:
                // One fill per direction for the common chart style, independent of zoom depth.
                let wick = CGRect(x:x-0.5,y:high.y,width:1,height:max(0.5,low.y-high.y))
                if c.isBullish { rising.addRect(wick); rising.addRect(rect) }
                else { falling.addRect(wick); falling.addRect(rect) }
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
                let h = f.bottom*0.11*ratio
                let bar = CGRect(x:x-w/2,y:f.bottom-h,width:w,height:h)
                if c.isBullish { positive.addRect(bar) } else { negative.addRect(bar) }
            }
        }
        plot.fill(rising,with:.color(green)); plot.fill(falling,with:.color(red))
        plot.fill(positive,with:.color(green.opacity(0.3))); plot.fill(negative,with:.color(red.opacity(0.3)))
        for out in outputs {
            let layer = out.isOverlay ? plot : g
            for level in out.horizontalLevels {
                let y = f.y(level.price)
                layer.line(CGPoint(x:0,y:y),CGPoint(x:min(f.width,f.x(f.rows.endIndex)-f.dx/2),y:y),Color(hex:level.colorHex),1,dash:[4,4])

            }
            let peak = out.volumeBins.reduce(0.0) { max($0,$1.totalVolume) }
            for bin in out.volumeBins where peak > 0 {
                let y = f.y(bin.priceLevel)
                let edge = min(f.width,f.x(f.rows.endIndex)-f.dx/2)
                layer.line(CGPoint(x:edge,y:y),CGPoint(x:edge*(1-0.3*bin.totalVolume/peak),y:y),.indigo.opacity(0.45),5)
            }
            // Bound both ends without scanning the entire viewport twice.
            let lower = first.timestamp.timeIntervalSince1970
            let upper = last.timestamp.timeIntervalSince1970
            var visible: [ArraySlice<IndicatorSeriesPoint>] = []
            visible.reserveCapacity(out.series.count)
            for name in out.series.keys.sorted() where name != "BUY" && name != "SELL" {
                guard let points = out.series[name] else { continue }
                var a = 0, b = points.count
                while a < b {
                    let m = (a+b)/2
                    if points[m].time < lower { a = m+1 } else { b = m }
                }
                let start = a
                b = points.count
                while a < b {
                    let m = (a+b)/2
                    if points[m].time <= upper { a = m+1 } else { b = m }
                }
                visible.append(points[start..<a])
            }
            var minV = Double.infinity, maxV = -Double.infinity
            if !out.isOverlay {
                for series in visible { for point in series { minV = min(minV,point.value); maxV = max(maxV,point.value) } }
            }
            let range = max(1e-12,maxV-minV)
            for (j,line) in visible.enumerated() {
                var path = Path()
                var bar = f.rows.startIndex
                for (k,p) in line.enumerated() {
                    while bar < f.rows.endIndex && f.rows[bar].timestamp.timeIntervalSince1970 < p.time { bar += 1 }
                    let y = out.isOverlay ? f.y(p.value) : f.height - 6 - (p.value-minV)/range * max(1,f.height-f.bottom-17)
                    let pt = CGPoint(x:f.x(bar),y:y)
                    if k == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
                }
                layer.stroke(path,with:.color(Color(hex:j == 0 ? out.colorHex : out.secondaryColorHex)),lineWidth:out.lineWidth)
            }
        }
        for finding in findings.prefix(5) {
            let idx = f.index(finding.time.timeIntervalSince1970)
            if f.rows.indices.contains(idx) {
                plot.fill(Path(ellipseIn:CGRect(x:f.x(idx)-3,y:f.y(finding.price)-3,width:6,height:6)),with:.color(.orange))
            }
        }
        let names = outputs.filter { !$0.isOverlay }.map(\.label).joined(separator:" · ")
        if !names.isEmpty && f.height-f.bottom > 16 {
            let limit = max(4,Int(f.width/6.5))
            g.note(names.count > limit ? String(names.prefix(limit-1))+"…":names,x:6,y:f.bottom+7,color:.primary)
        }
        guard lensX == nil,!future else { return }
        g.note(first.timestamp.formatted(date:.abbreviated,time:.shortened),x:4,y:f.height+11)
        if f.width > 294 { g.note(last.timestamp.formatted(date:.abbreviated,time:.shortened),x:f.width,y:f.height+11,anchor:.trailing) }
    }
}
