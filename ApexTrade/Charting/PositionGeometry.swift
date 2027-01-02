import SwiftUI

extension ChartFrame {
    func candleWidth(_ bar:Candle) -> CGFloat {
        guard let maximum = volumeScale,maximum > 0 else { return max(0.6,dx*0.72) }
        return max(0.6,dx*(0.2+0.78*sqrt(max(0,bar.volume)/maximum)))
    }
}

extension DrawingObject {
    // Time anchors remain the true interval. Only the projection spans the candle body.
    func handles(in f:ChartFrame) -> [CGPoint] {
        guard let tf = candleInterval,anchors.count == 2,tf == f.interval,!f.synthetic else { return anchors.map(f.point) }
        let i = f.index(anchors[0].time)
        guard i < f.data.count,f.data[i].timestamp.timeIntervalSince1970 == anchors[0].time else { return anchors.map(f.point) }
        let half = f.candleWidth(f.data[i])/2
        return [CGPoint(x:f.x(i)-half,y:f.y(anchors[0].price)),CGPoint(x:f.x(i)+half,y:f.y(anchors[1].price))]
    }

    mutating func releaseCandle(in f:ChartFrame) {
        guard candleInterval != nil else { return }
        let points = handles(in:f)
        for i in points.indices { anchors[i].time = f.timestamp(f.origin+points[i].x/f.dx-0.5) }
        candleInterval = nil
    }

    var isPosition:Bool { type == .longPosition || type == .shortPosition }

    // Only the computed leg is rounded. Neither entry nor the fixed leg is rewritten.
    func adjusted(ratio:Double,fixedTarget:Bool,tick:Double) -> Self? {
        guard isPosition,anchors.count == 3,ratio.isFinite,ratio > 0,tick.isFinite,tick > 0 else { return nil }
        let direction = type == .longPosition ? 1.0 : -1.0
        let entry = anchors[0].price
        let fixed = anchors[fixedTarget ? 2:1].price
        let delta = fixed-entry
        guard (fixedTarget ? delta : -delta)*direction > 0 else { return nil }
        let value = entry - (fixedTarget ? delta/ratio:delta*ratio)
        var next = self
        next.anchors[fixedTarget ? 1:2].price = (value/tick).rounded()*tick
        guard let plan = PositionPlan(next),min(plan.risk,plan.reward) >= tick*0.999999 else { return nil }
        return next
    }

    mutating func setHandle(_ index:Int,to point:DrawingAnchor,tick:Double) -> Bool {
        var next = self
        next.anchors[index] = point
        if isPosition {
            if let ratio = lockedRewardPerRisk {
                guard let adjusted = next.adjusted(ratio:ratio,fixedTarget:index == 0 ? keepTarget == true:index == 2,tick:tick) else { return false }
                next = adjusted
            } else if PositionPlan(self) != nil && PositionPlan(next) == nil { return false }
        }
        self = next
        return true
    }
}

struct PositionBounds {
    let target,stop:CGRect
    let entryY:CGFloat
    init(_ entry:CGPoint,_ sl:CGPoint,_ tp:CGPoint,plotWidth:CGFloat = .infinity) {
        let left = min(entry.x,sl.x,tp.x), right = max(entry.x,sl.x,tp.x)
        let width = max(right-left,min(84,plotWidth))
        // Expand only on screen. Never change saved prices, time or drag anchors.
        let x = right < 0 ? right-width : left > plotWidth ? left : min(left,max(right-width,plotWidth-width))
        entryY = entry.y
        target = CGRect(x:x,y:min(tp.y,entry.y),width:width,height:abs(tp.y-entry.y))
        stop = CGRect(x:x,y:min(sl.y,entry.y),width:width,height:abs(sl.y-entry.y))
    }
}
