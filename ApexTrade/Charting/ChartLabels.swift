import SwiftUI

/// Short-lived per overlay pass. Priority buckets preserve insertion order for equal ranks.
final class ChartLabels {
    struct Item {
        let text:String
        let point:CGPoint
        let color:Color
    }
    private var buckets = Array(repeating:[Item](),count:4)
    private(set) var used:[CGRect] = []
    func reserve(_ box:CGRect) { used.append(box) }
    func add(_ text:String,_ point:CGPoint,_ tint:Color,_ priority:Int = 1) {
        guard !text.isEmpty, buckets[priority].count < 64 else { return }
        buckets[priority].append(Item(text:String(text.prefix(280)),point:point,color:tint))
    }
    func place(_ p:CGPoint,size:CGSize,in bounds:CGRect) -> CGRect? {
        guard size.width <= bounds.width,size.height <= bounds.height,p.x.isFinite,p.y.isFinite else { return nil }
        let left = p.x - size.width - 9, right = p.x + 9
        let xs = p.x > bounds.midX ? [left,right] : [right,left]
        for offset in [0,-1,1,-2,2,-3,3,-4,4] {
            let y = min(bounds.maxY-size.height,max(bounds.minY,p.y-size.height/2 + CGFloat(offset)*(size.height+4)))
            for x in xs {
                let r = CGRect(x:min(bounds.maxX-size.width,max(bounds.minX,x)),y:y,width:size.width,height:size.height)
                let padded = r.insetBy(dx:-3,dy:-3)
                if !used.contains(where:{ $0.intersects(padded) }) {
                    used.append(r)
                    return r
                }
            }
        }
        return nil
    }
    func paint(_ g:GraphicsContext,_ f:ChartFrame) {
        let bounds = CGRect(x:3,y:3,width:f.width-6,height:f.bottom-6)
        guard bounds.width > 44,bounds.height > 22 else { return }
        var pending:[(GraphicsContext.ResolvedText,CGRect,Color)] = []
        for bucket in buckets.reversed() {
            for item in bucket where pending.count < 24 {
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

extension ChartFrame {
    func candleRange(at p:CGPoint,tool:DrawingToolType,tf:Timeframe) -> [DrawingAnchor]? {
        guard !synthetic,[.datePrice,.priceRange,.dateRange].contains(tool) else { return nil }
        let i = Int(floor(origin+p.x/dx))
        guard rows.indices.contains(i) else { return nil }
        let c = rows[i]
        guard p.y >= y(c.high)-3,p.y <= y(c.low)+3,abs(p.x-x(i)) <= max(2,dx*0.46) else { return nil }
        let time = c.timestamp.timeIntervalSince1970
        var calendar = Calendar(identifier:.iso8601)
        calendar.timeZone = TimeZone(secondsFromGMT:0)!
        let end = tf == .M1 ? (calendar.date(byAdding:.month,value:1,to:c.timestamp)?.timeIntervalSince1970 ?? time+tf.seconds) : time+tf.seconds
        return [DrawingAnchor(time:time,price:c.low,normalizedX:x(i)/width,normalizedY:y(c.low)/bottom),
                DrawingAnchor(time:end,price:c.high,normalizedX:(x(i)+dx)/width,normalizedY:y(c.high)/bottom)]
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
