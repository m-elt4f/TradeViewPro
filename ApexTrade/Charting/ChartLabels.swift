import SwiftUI

/// Short-lived per overlay pass. Priority buckets preserve insertion order for equal ranks.
final class ChartLabels {
    struct Item {
        let text:String
        let point:CGPoint
        let color:Color
    }
    struct Badge {
        let role:String
        let price:Double
        let y:CGFloat
        let selected:Bool
    }
    private var badges = [Badge]()
    func axis(_ role:String,_ price:Double,_ y:CGFloat,_ selected:Bool) {
        if badges.count < 24 || selected { badges.append(Badge(role:role,price:price,y:y,selected:selected)) }
    }
    static func slots(_ badges:[Badge],height:CGFloat) -> [(Badge,CGFloat)] {
        guard height >= 30 else { return [] }
        var result = [(Badge,CGFloat)]()
        let capacity = Int((height-28)/29)+1
        let selected = badges.filter { $0.selected && $0.y >= 0 && $0.y <= height }
            .prefix(capacity).sorted { $0.y < $1.y }
        var next:CGFloat = 14
        for (i,b) in selected.enumerated() {
            let limit = height-14-CGFloat(selected.count-1-i)*29
            let y = min(limit,max(next,b.y))
            result.append((b,y))
            next = y+29
        }
        for b in badges where !b.selected && b.y >= 0 && b.y <= height {
            let y = min(height-14,max(14,b.y))
            if !result.contains(where:{ abs($0.1-y) < 29 }) { result.append((b,y)) }
        }
        return result
    }
    static func gridNotes(_ g:GraphicsContext,_ f:ChartFrame,precision:Int,occupied:[(Badge,CGFloat)]) {
        guard f.bottom > 32 else { return }
        let divisions = max(1,Int(f.bottom/58))
        for i in 0...divisions {
            let y = max(8,min(f.bottom-8,f.bottom * Double(i)/Double(divisions)))
            guard !occupied.contains(where:{ abs($0.1-y) < 22 }) else { continue }
            let p = f.price(y)
            let label = f.scale == "Percent" && f.base != 0 ? PriceFormatter.signedPercent((p/f.base-1)*100) : PriceFormatter.format(p,precision:precision)
            g.note(label,x:f.width+4,y:y,color:.primary.opacity(0.8))
        }
    }
    func paintAxis(_ g:GraphicsContext,_ f:ChartFrame,precision:Int) {
        let layout = Self.slots(badges,height:f.bottom)
        Self.gridNotes(g,f,precision:precision,occupied:layout)
        for (badge,y) in layout {
            let tint = Color(hex:badge.role == "TP" ? "#006748":badge.role == "SL" ? "#AF2440":"#245478")
            let box = CGRect(x:f.width+5,y:y-13,width:64,height:26)
            g.line(CGPoint(x:f.width-4,y:badge.y),CGPoint(x:f.width+5,y:y),tint,1.5)
            g.fill(Path(roundedRect:box,cornerRadius:5),with:.color(tint))
            g.note(badge.role,x:box.midX,y:y-5.5,color:.white,anchor:.center)
            let amount = String(format:"%.*f",min(10,max(0,precision)),badge.price)
            let fontSize = min(10,96.0/Double(max(1,amount.count)))
            g.draw(Text(amount).font(.system(size:fontSize,weight:.bold,design:.monospaced)).foregroundColor(.white),at:CGPoint(x:box.midX,y:y+5.5),anchor:.center)
        }
    }
    private var buckets = Array(repeating:[Item](),count:4)
    private(set) var used:[CGRect] = []
    func reserve(_ box:CGRect) { used.append(box) }
    func add(_ text:String,_ point:CGPoint,_ tint:Color,_ priority:Int = 1) {
        guard !text.isEmpty, buckets[priority].count < 64 else { return }
        buckets[priority].append(Item(text:text.utf8.count <= 280 ? text:String(text.prefix(280)),point:point,color:tint))
    }
    func place(_ p:CGPoint,size:CGSize,in bounds:CGRect) -> CGRect? {
        guard size.width <= bounds.width,size.height <= bounds.height,p.x.isFinite,p.y.isFinite else { return nil }
        let left = p.x - size.width - 9, right = p.x + 9
        let rightSide = p.x > bounds.midX
        let x1 = min(bounds.maxX-size.width,max(bounds.minX,rightSide ? left:right))
        let x2 = min(bounds.maxX-size.width,max(bounds.minX,rightSide ? right:left))
        let free = used.withUnsafeBufferPointer { boxes -> CGRect? in
            for step in 0...8 {
                let offset = step.isMultiple(of:2) ? step/2 : -(step+1)/2
                let y = min(bounds.maxY-size.height,max(bounds.minY,p.y-size.height/2 + CGFloat(offset)*(size.height+4)))
                // Both horizontal candidates share the vertical overlap test.
                var primary = true,alternate = x1 != x2
                let top = y-3, bottom = y+size.height+3
                let end1 = x1+size.width+3, end2 = x2+size.width+3
                var i = 0
                while i < boxes.count {
                    let b = boxes[i]
                    i += 1
                    if b.origin.y > bottom || b.origin.y+b.size.height < top { continue }
                    let end = b.origin.x+b.size.width
                    if b.origin.x <= end1 && end >= x1-3 { primary = false }
                    if b.origin.x <= end2 && end >= x2-3 { alternate = false }
                    if !primary && !alternate { break }
                }
                if primary || alternate {
                    return CGRect(origin:CGPoint(x:primary ? x1:x2,y:y),size:size)
                }
            }
            return nil
        }
        if let free { used.append(free) }
        return free
    }
    func paint(_ g:GraphicsContext,_ f:ChartFrame) {
        let bounds = CGRect(x:3,y:3,width:f.width-6,height:f.bottom-6)
        guard bounds.width > 44,bounds.height > 22 else { return }
        var pending:[(GraphicsContext.ResolvedText,CGRect,Color)] = []
        pending.reserveCapacity(24)
        for bucket in buckets.reversed() {
            for item in bucket {
                if pending.count == 24 { break }
                let p = item.point
                guard p.y >= -4,p.y <= f.bottom+4,p.x >= -5,p.x <= f.width+5 else { continue }
                let text = g.resolve(Text(item.text).font(.system(size:11,weight:.semibold,design:.monospaced)).foregroundColor(.white))
                let measured = text.measure(in:CGSize(width:bounds.width-14,height:500))
                guard let r = place(p,size:CGSize(width:ceil(measured.width)+14,height:ceil(measured.height)+7),in:bounds) else { continue }
                if abs(r.midY-p.y)>9 { g.line(p,CGPoint(x:p.x < r.midX ? r.minX:r.maxX,y:r.midY),item.color.opacity(0.75),1) }
                pending.append((text,r,item.color))
            }
        }
        for (text,r,tint) in pending {
            let box = Path(roundedRect:r,cornerRadius:6)
            g.fill(box,with:.color(Color(hex:"#0B131E").opacity(0.94)))
            g.stroke(box,with:.color(tint),lineWidth:1)
            g.draw(text,in:r.insetBy(dx:6,dy:3))
        }
    }
}

enum CandlePreference {
    static let key = "drawing.fullCandle.v11"
    static let defaultFull = true
}

extension ChartFrame {
    func candleRange(at p:CGPoint,tool:DrawingToolType,tf:Timeframe,full:Bool = CandlePreference.defaultFull) -> [DrawingAnchor]? {
        guard !synthetic,[.datePrice,.priceRange,.dateRange].contains(tool) else { return nil }
        let i = Int(floor(origin+p.x/dx))
        guard rows.indices.contains(i) else { return nil }
        let c = rows[i]
        let half = candleWidth(c)/2
        guard p.y >= y(c.high)-3,p.y <= y(c.low)+3,abs(p.x-x(i)) <= min(dx/2,half+2) else { return nil }
        let low = full ? c.low:min(c.open,c.close)
        let high = full ? c.high:max(c.open,c.close)
        let time = c.timestamp.timeIntervalSince1970
        var calendar = Calendar(identifier:.iso8601)
        calendar.timeZone = TimeZone(secondsFromGMT:0)!
        let end = tf == .M1 ? (calendar.date(byAdding:.month,value:1,to:c.timestamp)?.timeIntervalSince1970 ?? time+tf.seconds) : time+tf.seconds
        return [DrawingAnchor(time:time,price:low,normalizedX:(x(i)-half)/width,normalizedY:y(low)/bottom),
                DrawingAnchor(time:end,price:high,normalizedX:(x(i)+half)/width,normalizedY:y(high)/bottom)]
    }
}

struct PositionPlan {
    let entry,stop,target,risk,reward,ratio:Double
    let long:Bool
    init?(_ object:DrawingObject) {
        guard [.longPosition,.shortPosition].contains(object.type),object.anchors.count == 3,
              object.anchors.allSatisfy({ $0.price.isFinite && $0.price > 0 }) else { return nil }
        long = object.type == .longPosition
        entry = object.anchors[0].price
        stop = object.anchors[1].price
        target = object.anchors[2].price
        risk = long ? entry-stop:stop-entry
        reward = long ? target-entry:entry-target
        guard risk > 0,reward > 0 else { return nil }
        ratio = PaperTradingEngine.calculateRiskReward(entry:entry,stopLoss:stop,takeProfit:target)
    }
    struct Estimate {
        let size,loss,gain,fees,margin:Double
    }
    func size(cash:Double,percent:Double,leverage:Double,bps:Double) -> Estimate? {
        guard cash.isFinite,cash > 0,percent > 0,percent <= 100,(1...20).contains(leverage),
              (0...500).contains(bps),risk + stop*0.005 < entry/leverage else { return nil }
        let budget = PaperTradingEngine.calculatePositionSize(accountEquity:cash,riskPercent:percent,entryPrice:entry,stopLossPrice:stop)
        let fees = (entry+stop)*bps/10000
        let units = min(budget.dollarRisk/(risk+fees),cash/(entry*(1/leverage+bps/10000)))
        guard units.isFinite,units > 0 else { return nil }
        return Estimate(size:units,loss:units*(risk+fees),gain:units*(reward-(entry+target)*bps/10000),fees:units*fees,margin:units*entry/leverage)
    }
}
