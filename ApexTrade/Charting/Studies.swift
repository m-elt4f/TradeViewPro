import SwiftUI

extension DrawingToolType {
    var scenario: Bool { self == .barsPattern || self == .ghostFeed || self == .positionForecast }
}

func sectorPath(_ a: CGPoint,_ b: CGPoint,_ c: CGPoint) -> Path {
    var path = Path()
    path.move(to:a)
    path.addArc(center:a,radius:hypot(b.x-a.x,b.y-a.y),startAngle:.radians(atan2(b.y-a.y,b.x-a.x)),endAngle:.radians(atan2(c.y-a.y,c.x-a.x)),clockwise:false)
    path.closeSubpath()
    return path
}

/// Owned by one chart. Retaining the source array makes buffer identity safe under copy-on-write.
final class StudyCache {
    private let lock = NSLock()
    private var source = [Candle]()
    private var profiles = [Range<Int>:(Double,Double,[Double])]()
    private var cumulative = [(Double,Double)]()
    private func prepare(_ rows: [Candle]) {
        let same = rows.count == source.count && rows.withUnsafeBufferPointer { a in
            source.withUnsafeBufferPointer { b in a.baseAddress == b.baseAddress }
        }
        if !same { profiles.removeAll(); cumulative.removeAll(keepingCapacity:true); source = rows }
    }
    func profile(_ bars: ArraySlice<Candle>,_ rows: [Candle]) -> (Double,Double,[Double])? {
        lock.lock(); defer { lock.unlock() }
        prepare(rows)
        if let saved = profiles[bars.indices] { return saved }
        if profiles.count >= 32 { profiles.removeAll() }
        let value = Study.profile(bars)
        profiles[bars.indices] = value
        return value
    }
    func curve(_ bars: ArraySlice<Candle>,_ frame: ChartFrame) -> [(Int,Double)] {
        lock.lock(); defer { lock.unlock() }
        guard !bars.isEmpty else { return [] }
        prepare(frame.data)
        if cumulative.isEmpty {
            var amount = 0.0,volume = 0.0
            cumulative.append((0,0))
            for c in source {
                if c.volume > 0 { amount += c.typicalPrice*c.volume; volume += c.volume }
                cumulative.append((amount,volume))
            }
        }
        let base = cumulative[bars.startIndex]
        let visible = bars.indices.clamped(to:frame.rows.indices)
        return visible.compactMap { i in
            let point = cumulative[i+1]
            guard point.1 > base.1 else { return nil }
            return (i,(point.0-base.0)/(point.1-base.1))
        }
    }
}

enum Study {
    static func price(_ p: Double) -> String { String(format:"%.8g",p) }
    static func change(_ entry: Double,_ p: Double) -> String {
        price(p)+(entry == 0 ? "" : String(format:" (%+.2f%%)",100*(p-entry)/abs(entry)))
    }
    static func vwap(_ bars: ArraySlice<Candle>,visible: Range<Int>) -> [(Int,Double)] {
        var value = 0.0, volume = 0.0
        var result = [(Int,Double)]()
        for i in bars.indices {
            if i >= visible.upperBound { break }
            let bar = bars[i]
            if bar.volume > 0 {
                volume += bar.volume
                value += (bar.high+bar.low+bar.close)/3*bar.volume
            }
            if volume > 0 && visible.contains(i) { result.append((i,value/volume)) }
        }
        return result
    }
    static func profile(_ bars: ArraySlice<Candle>) -> (Double,Double,[Double])? {
        guard let first = bars.first else { return nil }
        var low = first.low,high = first.high
        for c in bars { low = min(low,c.low); high = max(high,c.high) }
        let step = max(1e-12,(high-low)/24)
        var bins = [Double](repeating:0,count:24)
        for c in bars where c.volume > 0 {
            let typical = (c.high+c.low+c.close)/3
            let index = max(0,min(23,Int((typical-low)/step)))
            bins[index] += c.volume
        }
        return bins.contains(where:{$0 > 0}) ? (low,step,bins):nil
    }
}

extension DrawingObject {
    func sample(_ f: ChartFrame) -> ArraySlice<Candle> {
        let start = f.coordinate(anchors[0].time)
        let end = anchors.count == 1 ? Double(f.data.count-1) : f.coordinate(anchors[1].time)
        guard !f.data.isEmpty,min(start,end) >= -0.501,max(start,end) <= Double(f.data.count)-0.499 else { return f.data[0..<0] }
        let i = max(0,Int(min(start,end).rounded())),j = min(f.data.count-1,Int(max(start,end).rounded()))
        return f.data[i...j]
    }
    func studyHit(_ p: CGPoint,_ f: ChartFrame,_ pts: [CGPoint]) -> Bool {
        let bars = sample(f)
        guard let first = bars.first else { return false }
        if type == .anchoredVWAP {
            return f.analysis.curve(bars,f).contains { abs(f.x($0.0)-p.x) < max(12,f.dx/2) && abs(f.y($0.1)-p.y)<14 }
        }
        if type == .anchoredProfile || type == .fixedProfile {
            guard let (low,step,_) = f.analysis.profile(bars,f.data) else { return false }
            let x = max(0,f.x(bars.startIndex))
            return p.x >= x && p.x <= x+90 && p.y >= f.y(low+24*step)-12 && p.y <= f.y(low)+12
        }
        let index = Int(((p.x-pts[2].x)/f.dx).rounded())
        guard index >= 0 && index < bars.count else { return false }
        let bar = bars[bars.startIndex+index],delta = anchors[2].price-first.open
        return p.y >= f.y(bar.high+delta)-10 && p.y <= f.y(bar.low+delta)+10
    }
}

extension GraphicsContext {
    func panel(_ lines: [String],at a: CGPoint,in f: ChartFrame,color: Color) {
        f.labels?.add(lines.joined(separator:"\n"),CGPoint(x:min(f.width,max(0,a.x)),y:min(f.bottom,max(0,a.y))),color,3)
    }
    func paintStudy(_ item: DrawingObject,_ f: ChartFrame,_ points: [CGPoint],_ color: Color,selected: Bool) {
        func panel(_ lines: [String],at p: CGPoint,in frame: ChartFrame,color tint: Color) {
            if selected { self.panel(lines,at:p,in:frame,color:tint) }
        }
        let a = points[0],b = points.count > 1 ? points[1]:a
        let style = StrokeStyle(lineWidth:item.lineWidth,lineCap:.round,dash:item.inkStyle?.dash ?? [])
        if f.synthetic && [.anchoredVWAP,.fixedProfile,.anchoredProfile,.barsPattern,.ghostFeed].contains(item.type) {
            panel(["Switch to OHLC candles"],at:a,in:f,color:color); return
        }
        let bars = [.anchoredVWAP,.fixedProfile,.anchoredProfile,.barsPattern,.ghostFeed].contains(item.type) ? item.sample(f):f.rows
        func guide(_ p: CGPoint,_ q: CGPoint) { line(p,q,color,item.lineWidth,dash:style.dash) }
        switch item.type {
        case .sector:
            let path = sectorPath(a,b,points[2])
            fill(path,with:.color(color.opacity(0.17))); stroke(path,with:.color(color),style:style)
            guide(a,points[2])
        case .datePrice,.dateRange,.priceRange,.positionForecast:
            let start = item.anchors[0],end = item.anchors[1]
            var lines = [String]()
            if selected {
                let count = item.candleInterval != nil ? 1:Int(abs(f.coordinate(end.time)-f.coordinate(start.time)).rounded())
                let interval = Duration.seconds(abs(end.time-start.time)).formatted(.time(pattern:.hourMinuteSecond))
                if item.type == .positionForecast { lines.append("Manual scenario") }
                if item.type != .dateRange { lines.append("Δ "+Study.price(end.price-start.price)+" → "+Study.change(start.price,end.price)) }
                if item.type != .priceRange { lines.append("\(count) \(count == 1 ? "bar":"bars") · "+interval) }
            }
            if item.type == .datePrice || item.candleInterval != nil {
                let box = CGRect(x:min(a.x,b.x),y:min(a.y,b.y),width:abs(a.x-b.x),height:abs(a.y-b.y))
                if item.candleInterval == nil { fill(Path(box),with:.color(color.opacity(0.12))) }
                stroke(Path(box),with:.color(color),style:item.candleInterval == nil ? style:StrokeStyle(lineWidth:min(2,max(1.5,item.lineWidth)),dash:style.dash))
            }
            if item.candleInterval != nil {
                if abs(a.y-b.y) < 0.8 { guide(a,b) }
            } else if item.type == .dateRange { guide(a,CGPoint(x:b.x,y:a.y)); guide(CGPoint(x:b.x,y:a.y),b) }
            else { guide(a,b) }
            if item.type == .positionForecast {
                fill(Path(ellipseIn:CGRect(x:b.x-5,y:b.y-5,width:10,height:10)),with:.color(color))
                lines.append(Date(timeIntervalSince1970:end.time).formatted())
            }
            panel(lines,at:a,in:f,color:color)
        case .anchoredVWAP:
            let series = f.analysis.curve(bars,f)
            var path = Path()
            for (i,p) in series.enumerated() {
                let point = CGPoint(x:f.x(p.0),y:f.y(p.1))
                if i == 0 { path.move(to:point) } else { path.addLine(to:point) }
            }
            stroke(path,with:.color(color),style:style)
            if let v = series.last { panel(["VWAP ≈ "+Study.price(v.1)+" · OHLCV"],at:a,in:f,color:color) }
            else if a.x >= 0 && a.x <= f.width { panel(["No volume / range"],at:a,in:f,color:color) }
        case .anchoredProfile,.fixedProfile:
            guard let (low,step,bins) = f.analysis.profile(bars,f.data),let peak = bins.max() else {
                panel(["No volume / range"],at:a,in:f,color:color); return
            }
            if item.type == .fixedProfile { guide(a,b) }
            let x = max(0,f.x(bars.startIndex))
            for (i,v) in bins.enumerated() where v > 0 {
                let price = low+Double(i)*step
                let y = f.y(price+step)
                let box = CGRect(x:x,y:y,width:85*v/peak,height:max(1,f.y(price)-y))
                fill(Path(box),with:.color(color.opacity(v == peak ? 1:0.42)))
            }
            panel(["Volume · OHLCV estimate"],at:a,in:f,color:color)
        case .barsPattern,.ghostFeed:
            guide(a,b)
            let c = points[2]
            guard let first = bars.first else { panel(["Load source range"],at:c,in:f,color:color); return }
            let delta = item.anchors[2].price-first.open
            var path = Path()
            let from = max(0,Int(-c.x/f.dx)),to = min(bars.count,Int((f.width-c.x)/f.dx)+1)
            if from < to {
                for j in from..<to {
                    let bar = bars[bars.startIndex+j]
                    let x = c.x+CGFloat(j)*f.dx
                    let p = CGPoint(x:x,y:f.y(bar.close+delta))
                    if item.type == .barsPattern {
                        if j == from { path.move(to:p) } else { path.addLine(to:p) }
                    } else {
                        line(CGPoint(x:x,y:f.y(bar.high+delta)),CGPoint(x:x,y:f.y(bar.low+delta)),color.opacity(0.6),1)
                        line(CGPoint(x:x,y:f.y(bar.open+delta)),p,color.opacity(0.6),max(2,f.dx*0.56))
                    }
                }
                stroke(path,with:.color(color),style:style)
                if !selected { f.labels?.add("Manual",c,color,1) }
                panel(["Manual · "+item.type.rawValue],at:c,in:f,color:color)
            }
        default: break
        }
    }
}
