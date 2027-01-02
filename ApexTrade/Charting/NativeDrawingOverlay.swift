import SwiftUI

extension DrawingToolType {
    var free: Bool { self == .freehand || self == .brush || self == .highlight }
}

extension DrawingObject {
    func hit(_ p: CGPoint, frame f: ChartFrame) -> Bool {
        let points = handles(in:f)
        guard let a = points.first, points.count >= type.requiredAnchorCount else { return false }
        let b = points.count > 1 ? points[1] : a
        let c = points.count > 2 ? points[2] : b
        if candleInterval != nil {
            return CGRect(x:min(a.x,b.x),y:min(a.y,b.y),width:abs(b.x-a.x),height:abs(b.y-a.y))
                .insetBy(dx:-9,dy:-9).contains(p)
        }
        func near(_ x: CGPoint,_ y: CGPoint, ray: Bool = false, extended: Bool = false) -> Bool {
            let dx = y.x-x.x, dy = y.y-x.y
            var t = ((p.x-x.x)*dx+(p.y-x.y)*dy)/max(0.001,dx*dx+dy*dy)
            if !extended { t = max(0,t) }
            if !extended && !ray { t = min(1,t) }
            return hypot(p.x-x.x-t*dx,p.y-x.y-t*dy) < 13
        }
        if points.contains(where:{ hypot($0.x-p.x,$0.y-p.y) < 12 }) { return true }
        switch type {
        case .horizontalLine: return abs(p.y-a.y) < 13
        case .verticalLine: return abs(p.x-a.x) < 13
        case .textAnnotation:
            let extent = max(35,CGFloat(text.count)*7)
            let along = a.x > f.width/2 ? a.x-p.x : p.x-a.x
            return abs(p.y-a.y) < 16 && along >= -12 && along <= extent
        case .fixedProfile: return near(a,b) || studyHit(p,f,points)
        case .datePrice: return CGRect(x:min(a.x,b.x),y:min(a.y,b.y),width:abs(b.x-a.x),height:abs(b.y-a.y)).insetBy(dx:-10,dy:-10).contains(p) || near(a,b)
        case .dateRange: return abs(p.y-a.y)<13 && p.x >= min(a.x,b.x)-10 && p.x <= max(a.x,b.x)+10
        case .sector: return near(a,b) || near(a,c) || sectorPath(a,b,c).contains(p)
        case .anchoredVWAP,.anchoredProfile,.barsPattern,.ghostFeed:
            return studyHit(p,f,points)
        case .longPosition,.shortPosition:
            let zones = PositionBounds(a,b,c,plotWidth:f.width)
            return zones.target.union(zones.stop).insetBy(dx:-10,dy:-10).contains(p)
        case .rectangle,.supportResistanceZone:
            let left = type == .supportResistanceZone ? 0 : min(a.x,b.x,c.x)
            let right = type == .supportResistanceZone ? f.width : max(a.x,b.x,c.x,points.count == 3 ? a.x+45 : a.x)
            return (left-9...right+9).contains(p.x) && (min(a.y,b.y,c.y)-9...max(a.y,b.y,c.y)+9).contains(p.y)
        case .fibTime: return [0,1,2,3,5,8,13,21,34,55,89].contains { abs(a.x+CGFloat($0)*(b.x-a.x)-p.x)<12 }
        case .parallelChannel: return near(a,b) || near(c,CGPoint(x:c.x+b.x-a.x,y:c.y+b.y-a.y))
        case .fibRetracement,.fibExtension,.fibChannel:
            for ratio in Self.ratios {
                if type == .fibChannel {
                    let d = Self.channelOffset(a,b,c)*ratio
                    if near(CGPoint(x:a.x,y:a.y+d),CGPoint(x:b.x,y:b.y+d)) { return true }
                } else {
                    let y = type == .fibExtension ? c.y+(b.y-a.y)*ratio : b.y+(a.y-b.y)*ratio
                    if p.x >= min(a.x,b.x)-10 && abs(y-p.y)<10 { return true }
                }
            }
            return false
        case .freehand,.highlight,.brush:
            for i in 1..<points.count where near(points[i-1],points[i]) { return true }
            return false
        default: return near(a,b,ray:type == .ray,extended:type == .extended)
        }
    }

    static let ratios: [CGFloat] = [0,0.236,0.382,0.5,0.618,0.786,1,1.272,1.618]
    static func channelOffset(_ a: CGPoint,_ b: CGPoint,_ c: CGPoint) -> CGFloat {
        guard abs(b.x-a.x)>0.01 else { return c.y-a.y }
        return c.y-a.y-(c.x-a.x)*(b.y-a.y)/(b.x-a.x)
    }

    func translated(dx: CGFloat, dy: CGFloat, frame: ChartFrame) -> [DrawingAnchor] {
        anchors.map { a in
            var next = a
            next.time = frame.timestamp(frame.coordinate(a.time)+dx/frame.dx)
            next.price = frame.price(frame.y(a.price)+dy)
            return next
        }
    }
}

private extension Color {
    var mixOnPaper:Color {
        var r:CGFloat = 0,g:CGFloat = 0,b:CGFloat = 0,a:CGFloat = 0
        guard UIColor(self).getRed(&r,green:&g,blue:&b,alpha:&a) else { return self }
        let k = min(1,0.46/max(0.01,0.21*r+0.72*g+0.07*b))
        return Color(red:Double(r*k),green:Double(g*k),blue:Double(b*k))
    }
}

extension GraphicsContext {
    func positionWash(_ object:DrawingObject,in f:ChartFrame) {
        guard object.isPosition, PositionPlan(object) != nil else { return }
        let p = object.handles(in:f)
        let zones = PositionBounds(p[0],p[1],p[2],plotWidth:f.width)
        guard zones.stop.maxX >= 0,zones.stop.minX <= f.width else { return }
        wash(zones,light:f.light,opacity:object.opacity)
    }

    private func wash(_ zones:PositionBounds,light:Bool,opacity:Double) {
        let alpha = (light ? 0.24:0.32) + 0.13*min(1,max(0,opacity))
        fill(Path(zones.target),with:.color(Color(hex:light ? "#009957":"#00D682").opacity(alpha)))
        fill(Path(zones.stop),with:.color(Color(hex:light ? "#ED1841":"#FF3759").opacity(alpha)))
    }

    func paint(_ object: DrawingObject, in f: ChartFrame, selected: Bool, underpainted:Bool = false) {
        let points = object.handles(in:f)
        guard let a = points.first, points.count >= object.type.requiredAnchorCount else { return }
        let b = points.count >= 2 ? points[1] : a
        let c = points.count >= 3 ? points[2] : b
        let ink = Color(hex:object.colorHex)
        let color = (f.light ? ink.mixOnPaper:ink).opacity(object.isPosition ? max(0.55,object.opacity):object.opacity)
        let w = max(1,object.lineWidth)
        let dash = object.inkStyle?.dash ?? []
        func line(_ p: CGPoint,_ q: CGPoint,_ tint: Color,_ width: CGFloat) {
            self.line(p,q,tint,width,dash:dash)
        }
        let rect = CGRect(x:min(a.x,b.x),y:min(a.y,b.y),width:abs(b.x-a.x),height:abs(b.y-a.y))
        switch object.type {
        case .horizontalLine: line(CGPoint(x:0,y:a.y),CGPoint(x:f.width,y:a.y),color,w)
        case .verticalLine: line(CGPoint(x:a.x,y:0),CGPoint(x:a.x,y:f.bottom),color,w)
        case .rectangle, .supportResistanceZone:
            var box = rect
            if object.type == .supportResistanceZone { box.origin.x = 0; box.size.width = f.width }
            fill(Path(box),with:.color(color.opacity(0.16)))
            stroke(Path(box),with:.color(color),style:StrokeStyle(lineWidth:w,dash:dash))
        case .longPosition, .shortPosition:
            let regions = PositionBounds(a,b,c,plotWidth:f.width)
            guard let plan = PositionPlan(object) else {
                line(a,b,.orange,w); line(a,c,.orange,w)
                f.labels?.add(object.type == .longPosition ? "Long · SL < Entry < TP":"Short · TP < Entry < SL",a,.orange,selected ? 3:1)
                if selected { for p in points { fill(Path(ellipseIn:CGRect(x:p.x-6,y:p.y-6,width:12,height:12)),with:.color(.orange)) } }
                return
            }
            let left = regions.target.minX, right = regions.target.maxX
            guard right >= -8 && left <= f.width+8 else { return }
            let gain = Color(hex:f.light ? "#008558":"#18D799")
            let loss = Color(hex:f.light ? "#CF203F":"#FF5268")
            let alpha = max(0.75,object.opacity)
            if !underpainted { wash(regions,light:f.light,opacity:object.opacity) }
            for (tint,outer) in [(loss,b.y),(gain,c.y)] {
                var edge = Path()
                edge.move(to:CGPoint(x:left,y:a.y))
                edge.addLine(to:CGPoint(x:left,y:outer))
                edge.addLine(to:CGPoint(x:right,y:outer))
                edge.addLine(to:CGPoint(x:right,y:a.y))
                stroke(edge,with:.color(tint.opacity(alpha*0.86)),style:StrokeStyle(lineWidth:min(1.5,w*0.65),dash:dash))
            }
            self.line(CGPoint(x:left,y:a.y),CGPoint(x:right,y:a.y),color,min(w,3))
            f.labels?.axis("Entry",plan.entry,a.y,selected)
            f.labels?.axis("TP",plan.target,c.y,selected)
            f.labels?.axis("SL",plan.stop,b.y,selected)
            if selected {
                let detail = String(format:"1 : %.2f\nTP +%.2f%%  SL −%.2f%%",plan.ratio,plan.reward/plan.entry*100,plan.risk/plan.entry*100)
                f.labels?.add(detail,CGPoint(x:min(f.width,max(0,right)),y:a.y),color,3)
            }
        case .fibRetracement, .fibExtension, .fibChannel:
            for ratio in DrawingObject.ratios {
                if object.type == .fibChannel {
                    let offset = DrawingObject.channelOffset(a,b,c)*ratio
                    line(CGPoint(x:a.x,y:a.y+offset),CGPoint(x:b.x,y:b.y+offset),color,w)
                } else {
                    let y = object.type == .fibExtension ? c.y+(b.y-a.y)*ratio : b.y+(a.y-b.y)*ratio
                    line(CGPoint(x:rect.minX,y:y),CGPoint(x:f.width,y:y),color,w)
                    f.labels?.add(String(format:"%.3f",ratio),CGPoint(x:max(2,rect.minX),y:y),color,selected ? 3:0)
                }
            }
        case .fibTime:
            for n in [0,1,2,3,5,8,13,21,34,55,89] {
                let x = a.x+Double(n)*(b.x-a.x)
                line(CGPoint(x:x,y:0),CGPoint(x:x,y:f.bottom),color,w)
            }
        case .textAnnotation: f.labels?.add(object.text,a,color,selected ? 3:1)
        case .datePrice,.dateRange,.priceRange,.positionForecast,.sector,.barsPattern,.ghostFeed,.anchoredVWAP,.fixedProfile,.anchoredProfile:
            paintStudy(object,f,points,color,selected:selected)
        case .trendLine: line(a,b,color,w)
        case .ray, .extended:
            let factor = 2 * (f.width+f.bottom+abs(a.x)+abs(a.y)+abs(b.x)+abs(b.y))/max(0.01,hypot(b.x-a.x,b.y-a.y))
            let dx = (b.x-a.x)*factor, dy = (b.y-a.y)*factor
            line(object.type == .ray ? a : CGPoint(x:a.x-dx,y:a.y-dy),CGPoint(x:b.x+dx,y:b.y+dy),color,w)
        case .parallelChannel:
            line(a,b,color,w); line(c,CGPoint(x:c.x+b.x-a.x,y:c.y+b.y-a.y),color,w)
        case .arrow:
            line(a,b,color,w)
            let angle = atan2(b.y-a.y,b.x-a.x)
            for t in [angle+0.45,angle-0.45] { line(b,CGPoint(x:b.x-12*cos(t),y:b.y-12*sin(t)),color,w) }
        case .freehand, .brush, .highlight:
            var shape = Path()
            shape.addLines(points)
            let weight = object.type == .highlight ? 12.0 : (object.type == .brush ? 3 : 1)
            stroke(shape,with:.color(color.opacity(object.type == .highlight ? 0.32 : 1)),style:StrokeStyle(lineWidth:w*weight,lineCap:.round,lineJoin:.round,dash:dash))
        }
        if selected && !object.isLocked {
            for p in points where !object.type.free || p == a || p == points.last {
                if object.candleInterval != nil {
                    stroke(Path(ellipseIn:CGRect(x:p.x-3,y:p.y-3,width:6,height:6)),with:.color(color),lineWidth:1.6)
                    continue
                }
                f.labels?.reserve(CGRect(x:p.x-6,y:p.y-6,width:12,height:12))
                fill(Path(ellipseIn:CGRect(x:p.x-7,y:p.y-7,width:14,height:14)),with:.color(.black))
                fill(Path(ellipseIn:CGRect(x:p.x-6,y:p.y-6,width:12,height:12)),with:.color(.white))
                fill(Path(ellipseIn:CGRect(x:p.x-4,y:p.y-4,width:8,height:8)),with:.color(color))
            }
        }
    }
}
