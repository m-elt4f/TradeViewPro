import XCTest
@testable import ApexTrade

final class DenseBenchmarks:XCTestCase {
    // Same fixed dense overlay and viewport work on both sides of the upgrade.
    func testDenseChart() {
        let bars = (0..<4000).map { i in
            Candle(timestamp:Date(timeIntervalSince1970:Double(i)*300),open:103,high:115,low:90,close:105,volume:80)
        }
        let lines = (0..<96).map { i in
            DrawingAnchor(time:Double(3900+i)*300,price:100+Double(i%6),normalizedX:0,normalizedY:0)
        }
        let outputs = [14,20,50,100].map { TechnicalIndicators.ema(bars.map(\.close),period:$0) }
        let screen = CGSize(width:440,height:620)
        let bounds = CGRect(x:3,y:3,width:364,height:450)
        let labelSize = CGSize(width:91,height:21)
        measure {
            var view = Viewport()
            view.bars = 140
            var total = 0
            for step in 0..<20 {
                view.pan(Double(step)*0.4,data:bars)
                let frame = ChartFrame(bars,view,screen,"Linear",oscillator:true)
                let labels = ChartLabels()
                for anchor in lines {
                    _ = labels.place(frame.point(anchor),size:labelSize,in:bounds)
                }
                for series in outputs {
                    for i in frame.rows.indices where frame.y(series[i] ?? 0) > 0 { total += 1 }
                }
                total += labels.used.count
            }
            XCTAssertGreaterThan(total,10000)
        }
    }
}
