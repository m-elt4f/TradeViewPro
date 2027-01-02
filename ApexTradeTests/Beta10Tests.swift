import XCTest
import SwiftUI
@testable import ApexTrade

final class Beta10Tests:XCTestCase {
    private func position(_ long:Bool) -> DrawingObject {
        let prices:[Double] = long ? [100,97,106]:[100,103,94]
        return DrawingObject(symbolID:"test",type:long ? .longPosition:.shortPosition,anchors:prices.enumerated().map { i,p in
            DrawingAnchor(time:i == 0 ? 0:300,price:p,normalizedX:0,normalizedY:0)
        })
    }
    func testAdjacentZonesAndSlots() {
        for long in [true,false] {
            let zones = PositionBounds(CGPoint(x:49,y:100),CGPoint(x:80,y:long ? 125:75),CGPoint(x:87,y:long ? 50:150))
            XCTAssertEqual(zones.stop.width,84)
            XCTAssertEqual(zones.target.minX,zones.stop.minX)
            XCTAssertEqual(zones.target.width,zones.stop.width)
            XCTAssertEqual(long ? zones.target.maxY:zones.target.minY,zones.entryY)
            XCTAssertEqual(long ? zones.stop.minY:zones.stop.maxY,zones.entryY)
        }
        let badges = (0..<20).map { ChartLabels.Badge(role:"TP",price:Double($0),y:3,selected:$0 >= 17) }
        let slots = ChartLabels.slots(badges,height:125)
        XCTAssertEqual(slots.count,3)
        XCTAssertTrue(slots.allSatisfy { $0.0.selected && $0.1 >= 14 && $0.1 <= 111 })
        for i in 1..<slots.count { XCTAssertGreaterThanOrEqual(abs(slots[i-1].1-slots[i].1),29) }
    }

    func testRiskRewardAndLockedDrag() throws {
        for long in [true,false] {
            let item = position(long)
            for r in [1,2,3,4,0.5,1.0/3,1.37] {
                for fixed in [true,false] {
                    let updated = try XCTUnwrap(item.adjusted(ratio:r,fixedTarget:fixed,tick:0.01))
                    let p = try XCTUnwrap(PositionPlan(updated))
                    XCTAssertEqual(p.entry,100)
                    XCTAssertEqual(updated.anchors[fixed ? 2:1],item.anchors[fixed ? 2:1])
                    XCTAssertEqual(p.ratio,r,accuracy:0.006)
                }
            }
            for r in [0,-1,Double.infinity,Double.nan,0.00001] {
                XCTAssertNil(item.adjusted(ratio:r,fixedTarget:false,tick:0.01))
            }
            var locked = item
            locked.lockedRewardPerRisk = 2
            var stop = item.anchors[1]
            stop.price = long ? 95:105
            XCTAssertTrue(locked.setHandle(1,to:stop,tick:0.01))
            XCTAssertEqual(locked.anchors[2].price,long ? 110:90)
            var target = item.anchors[2]
            target.price = long ? 107:93
            XCTAssertTrue(locked.setHandle(2,to:target,tick:0.01))
            XCTAssertEqual(locked.anchors[1].price,long ? 96.5:103.5)
            XCTAssertFalse(locked.setHandle(1,to:item.anchors[0],tick:0.01))
            let roundTrip = try JSONDecoder().decode(DrawingObject.self,from:JSONEncoder().encode(locked))
            XCTAssertEqual(roundTrip,locked)
            XCTAssertNil(try JSONDecoder().decode(DrawingObject.self,from:JSONEncoder().encode(item)).lockedRewardPerRisk)
        }
    }

    private func rows(_ tf:Timeframe) -> [Candle] {
        let end = History.bucket(Date(),tf)
        return (0..<100).map { i -> Candle in
            let p = 90.0+Double(i%9)*8
            let close = p+(i.isMultiple(of:2) ? 3.0 : -5.0)
            return Candle(timestamp:end.addingTimeInterval(Double(i-100)*tf.seconds),open:p,high:p+8,low:p-10,close:close,volume:Double(i+1))
        }
    }

    func testCompactPositionLayout() {
        for x:CGFloat in [0,160,365] {
            let b = PositionBounds(CGPoint(x:x,y:80),CGPoint(x:x+1,y:88),CGPoint(x:x+2,y:64),plotWidth:370)
            XCTAssertEqual(b.stop.width,84)
            XCTAssertEqual(b.stop.minX,b.target.minX)
            XCTAssertLessThanOrEqual(b.stop.maxX,370)
            XCTAssertEqual(b.target.maxY,b.stop.minY)
        }
    }

    @MainActor func testDeskAndFullWickRendering() throws {
        XCTAssertGreaterThanOrEqual(Desk.target,44)
        XCTAssertGreaterThanOrEqual(Desk.row,Desk.target)
        XCTAssertTrue(CandlePreference.defaultFull)
        XCTAssertNotEqual(CandlePreference.key,"drawing.fullCandle")
        let size = CGSize(width:440,height:420)
        var data = rows(.m5)
        for i in [92,95,98] {
            let close:Double = i == 92 ? 138 : i == 95 ? 102:120
            data[i] = Candle(timestamp:data[i].timestamp,open:120,high:161,low:79,close:close,volume:12)
        }
        var v = Viewport()
        v.bars = 9
        for light in [false,true] {
            var f = ChartFrame(data,v,size,"Linear",oscillator:false)
            f.interval = .m5
            f.light = light
            var items = [DrawingObject]()
            for i in [92,95,98] {
                let pair = try XCTUnwrap(f.candleRange(at:CGPoint(x:f.x(i),y:f.y(120)),tool:.datePrice,tf:.m5))
                var item = DrawingObject(symbolID:"test",type:.datePrice,anchors:pair)
                item.candleInterval = .m5
                let decoded = try JSONDecoder().decode(DrawingObject.self,from:JSONEncoder().encode(item))
                let h = decoded.handles(in:f)
                XCTAssertEqual(h[0].y,f.y(79),accuracy:0.001)
                XCTAssertEqual(h[1].y,f.y(161),accuracy:0.001)
                items.append(decoded)
            }
            let frame = f, marks = items
            let layer = PriceLayer(f:frame,outputs:[],type:.candlestick,precision:2,findings:[],up:"#13BB94",down:"#F43F5E")
            let chart = Canvas { g,_ in
                var current = frame
                current.labels = ChartLabels()
                layer.render(&g,current)
                for (index,item) in marks.enumerated() { g.paint(item,in:current,selected:index == 1) }
                current.labels?.paint(g,current)
            }.frame(width:size.width,height:size.height).background(light ? Color.white:Color.black)
                .environment(\.colorScheme,light ? .light:.dark)
            let renderer = ImageRenderer(content:chart)
            renderer.scale = 2
            let shot = XCTAttachment(image:try XCTUnwrap(renderer.uiImage))
            shot.name = light ? "WickLight":"WickDark"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }

    func testCandleEdgesAndInterval() throws {
        for tf in [Timeframe.m5,.m15,.h1,.h4] {
            var data = rows(tf)
            var camera = Viewport()
            camera.pan(2.35,data:data)
            var f = ChartFrame(data,camera,CGSize(width:440,height:680),"Linear",oscillator:true)
            f.interval = tf
            for i in [64,65] {
                let c = data[i]
                let point = CGPoint(x:f.x(i)+f.dx*0.3,y:f.y(c.close))
                for tool in [DrawingToolType.priceRange,.datePrice,.dateRange] {
                    let body = try XCTUnwrap(f.candleRange(at:point,tool:tool,tf:tf,full:false))
                    let full = try XCTUnwrap(f.candleRange(at:point,tool:tool,tf:tf))
                    XCTAssertEqual(body.map(\.price),[min(c.open,c.close),max(c.open,c.close)])
                    XCTAssertEqual(full.map(\.price),[c.low,c.high])
                    XCTAssertEqual(body[0].time,c.timestamp.timeIntervalSince1970)
                    XCTAssertEqual(body[1].time-body[0].time,tf.seconds)
                    var item = DrawingObject(symbolID:"test",type:tool,anchors:body)
                    item.candleInterval = tf
                    var v = camera
                    v.zoom(1.45,from:0.5,to:0.48,data:data)
                    v.vertical = 1.2
                    data[data.count-1] = Candle(timestamp:data.last!.timestamp,open:92,high:222,low:80,close:100,volume:145)
                    var other = ChartFrame(data,v,CGSize(width:920,height:300),"Log",oscillator:false)
                    other.interval = tf
                    for frame in [f,other] {
                        let points = item.handles(in:frame)
                        XCTAssertEqual((points[0].x+points[1].x)/2,frame.x(i),accuracy:1e-7)
                        XCTAssertEqual(points[1].x-points[0].x,frame.candleWidth(c),accuracy:1e-7)
                        XCTAssertEqual(frame.price(points[1].y),max(c.open,c.close),accuracy:1e-7)
                        XCTAssertTrue(item.hit(points[0],frame:frame))
                    }
                    let old = item.handles(in:other)
                    item.releaseCandle(in:other)
                    XCTAssertNil(item.candleInterval)
                    XCTAssertEqual(item.handles(in:other)[1].x,old[1].x,accuracy:1e-7)
                }
            }
        }
    }

    func testLiveStudyParity() throws {
        var data = rows(.m5)
        let last = data.removeLast()
        for type in [IndicatorType.ema,.rsi] {
            let config = IndicatorConfig(type:type)
            var prior = TechnicalIndicators.compute(config:config,candles:data+[last])
            for close in [120.45,89.24,133.5,118.0] {
                let bars = data+[Candle(timestamp:last.timestamp,open:100,high:140,low:85,close:close,volume:10)]
                let revision = type == .rsi ? TechnicalIndicators.reviseRSI(config,rows:bars,prior:prior):TechnicalIndicators.reviseEMA(config,rows:bars,prior:prior)
                prior = try XCTUnwrap(revision)
                let full = TechnicalIndicators.compute(config:config,candles:bars)
                XCTAssertEqual(prior.series["main"]?.map(\.value),full.series["main"]?.map(\.value))
            }
        }
    }

    func testDirectBilingualAnswers() {
        let data = rows(.m5)
        let symbol = SymbolCatalog.usd[0]
        let thread = ChartThread()
        thread.previous = ChartRequest(symbol:symbol,interval:.m5)
        XCTAssertEqual(thread.request("حمایت کجاست؟",symbol:SymbolCatalog.usd[1],tf:.h1)?.symbol.id,symbol.id)
        XCTAssertEqual(ChartTopic.parse("What about volume?"),.volume)
        XCTAssertNil(ChartTopic.parse("Buy it for me"))
        for en in [true,false] {
            let all = ChartResearch.report(symbol:symbol,tf:.m5,rows:data,english:en)
            let answer = ChartResearch.report(symbol:symbol,tf:.m5,rows:data,english:en,topic:.support)
            XCTAssertTrue(answer.contains(en ? "Support:":"حمایت:"))
            XCTAssertFalse(answer.contains("RSI"))
            XCTAssertTrue(answer.count < all.count)
            XCTAssertTrue(all.contains(en ? "MACD":"\u{2066}MACD\u{2069}"))
            XCTAssertTrue(all.contains(en ? "Scenarios":"سناریوها:"))
            XCTAssertFalse(all.contains("buyCount"))
            if !en { XCTAssertTrue(all.contains("٫")); XCTAssertTrue(all.contains("،")) }
        }
    }

    @MainActor func testMissingDataBubble() throws {
        for en in [true,false] {
            let text = ChartResearch.report(symbol:SymbolCatalog.usd[0],tf:.m5,rows:[],english:en,topic:.volume)
            XCTAssertTrue(text.contains(en ? "Insufficient":"۵۵"))
            XCTAssertFalse(text.contains("RSI"))
            let bubble = MessageBubble(item:ChartMessage(user:false,text:text,rtl:!en)).padding().frame(width:410)
                .background(Color.black).environment(\.colorScheme,.dark)
            let renderer = ImageRenderer(content:bubble)
            let shot = XCTAttachment(image:try XCTUnwrap(renderer.uiImage))
            shot.name = en ? "MissingEN":"MissingFA"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }
}
