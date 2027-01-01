import SwiftUI

extension DrawingToolType {
    var free: Bool { self == .freehand || self == .brush || self == .highlight }
}

extension GraphicsContext {
    func paint(_ object: DrawingObject, in f: ChartFrame, selected: Bool) {
        let points = object.anchors.map { f.point($0) }
        guard let a = points.first, points.count >= object.type.requiredAnchorCount else { return }
        let b = points.count >= 2 ? points[1] : a
        let c = points.count >= 3 ? points[2] : b
        let color = Color(hex:object.colorHex).opacity(object.opacity)
        let w = object.lineWidth
        let rect = CGRect(x:min(a.x,b.x),y:min(a.y,b.y),width:abs(b.x-a.x),height:abs(b.y-a.y))
        switch object.type {
        case .horizontalLine: line(CGPoint(x:0,y:a.y),CGPoint(x:f.width,y:a.y),color,w)
        case .verticalLine: line(CGPoint(x:a.x,y:0),CGPoint(x:a.x,y:f.bottom),color,w)
        case .rectangle, .supportResistanceZone:
            var box = rect
            if object.type == .supportResistanceZone { box.origin.x = 0; box.size.width = f.width }
            fill(Path(box),with:.color(color.opacity(0.16)))
            stroke(Path(box),with:.color(color),lineWidth:w)
        case .longPosition, .shortPosition:
            let sign = object.type == .longPosition ? 1.0 : -1.0
            let entry = object.anchors[0].price
            let risk = sign * (entry-object.anchors[1].price)
            let profit = sign * (object.anchors[2].price-entry)
            let right = max(a.x+45,b.x,c.x)
            for (p,tint) in [(b,Color.red),(c,Color.green)] {
                fill(Path(CGRect(x:a.x,y:min(p.y,a.y),width:right-a.x,height:abs(p.y-a.y))),with:.color(tint.opacity(0.18)))
            }
            line(a,CGPoint(x:right,y:a.y),color,w)
            note(risk > 0 && profit > 0 ? String(format:"R/R %.2f",profit/risk) : "Check stop & target",x:a.x,y:a.y-8,color:color)
        case .fibRetracement, .fibExtension, .fibChannel:
            for ratio in [0.0,0.236,0.382,0.5,0.618,0.786,1,1.272,1.618] {
                if object.type == .fibChannel {
                    let offset = (c.y-a.y) * ratio
                    line(CGPoint(x:a.x,y:a.y+offset),CGPoint(x:b.x,y:b.y+offset),color,w)
                } else {
                    let y = object.type == .fibExtension ? c.y+(b.y-a.y)*ratio : b.y+(a.y-b.y)*ratio
                    line(CGPoint(x:rect.minX,y:y),CGPoint(x:f.width,y:y),color,w)
                    note(String(format:"%.3f",ratio),x:rect.minX,y:y-7,color:color)
                }
            }
        case .fibTime:
            for n in [0,1,2,3,5,8,13,21,34,55,89] {
                let x = a.x+Double(n)*(b.x-a.x)
                line(CGPoint(x:x,y:0),CGPoint(x:x,y:f.bottom),color,w)
            }
        case .textAnnotation: note(object.text,x:a.x,y:a.y,color:color)
        case .priceRange:
            line(a,b,color,w)
            note(String(format:"%+.4f · %.1fh",object.anchors[1].price-object.anchors[0].price,
                        abs(object.anchors[1].time-object.anchors[0].time)/3600),x:a.x,y:a.y-8,color:color)
        case .ray, .extended:
            let factor = 2 * (f.width+f.bottom)/max(0.01,hypot(b.x-a.x,b.y-a.y))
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
            stroke(shape,with:.color(color.opacity(object.type == .highlight ? 0.32 : 1)),style:StrokeStyle(lineWidth:w*weight,lineCap:.round,lineJoin:.round))
        case .trendLine: line(a,b,color,w)
        }
        if selected && !object.isLocked {
            for p in points where !object.type.free || p == a || p == points.last {
                fill(Path(ellipseIn:CGRect(x:p.x-4,y:p.y-4,width:8,height:8)),with:.color(color))
            }
        }
    }
}
