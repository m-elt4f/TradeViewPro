import XCTest
@testable import ApexTrade

final class ChartInteractionTests: XCTestCase {
    private func sample(_ n: Int) -> [Candle] {
        (0..<n).map { i in
            Candle(timestamp:Date(timeIntervalSince1970:Double(i)*60),open:99,high:104,low:98,close:102,volume:10)
        }
    }
    private func frame(_ rows: [Candle],_ v: Viewport) -> ChartFrame {
        ChartFrame(rows,v,CGSize(width:470,height:600),"Linear",oscillator:false)
    }
    func testFutureWindowAndEditing() throws {
        let symbol = SymbolCatalog.usd[0]
        for tf in [Timeframe.m5,.h4,.m15,.d1] {
            let bars = (0..<520).map { i in
                Candle(timestamp:Date(timeIntervalSince1970:Double(i)*tf.seconds),open:99,high:104,low:98,close:102,volume:10)
            }
            let rows = Array(bars.prefix(500))
            var camera = Viewport()
            let live = frame(rows,camera)
            camera.pan(-100.25,data:rows)
            camera.preserveScale(live,vertical:1)
            var blank = frame(rows,camera)
            blank.timeline = PlanningClock(rows.last!.timestamp,tf,symbol)
            XCTAssertTrue(blank.rows.isEmpty)
            XCTAssertEqual(blank.low,live.low,accuracy:1e-8)
            let a = blank.anchor(CGPoint(x:95,y:200),magnet:true)
            let b = blank.anchor(CGPoint(x:270,y:300),magnet:true)
            let c = blank.anchor(CGPoint(x:270,y:80),magnet:true)
            XCTAssertGreaterThan(a.time,rows.last!.timestamp.timeIntervalSince1970)
            XCTAssertEqual(b.time-a.time,175/blank.dx*tf.seconds,accuracy:0.001)
            var item = DrawingObject(symbolID:symbol.id,type:.longPosition,anchors:[a,b,c])
            XCTAssertTrue(item.hit(CGPoint(x:180,y:190),frame:blank))
            XCTAssertTrue(item.setHandle(2,to:blank.anchor(CGPoint(x:270,y:50),magnet:true),tick:0.01))
            XCTAssertEqual(item.handles(in:blank)[2].y,50,accuracy:0.001)
            let line = DrawingObject(symbolID:symbol.id,type:.trendLine,anchors:[a,b])
            XCTAssertTrue(line.hit(CGPoint(x:182.5,y:250),frame:blank))
            var later = frame(bars,camera)
            later.timeline = PlanningClock(bars.last!.timestamp,tf,symbol)
            XCTAssertTrue(later.rows.isEmpty)
            XCTAssertEqual(later.point(a).x,95,accuracy:1e-5)
            camera.zoom(1.5,from:95.0/400,to:0.5,data:bars)
            var rotated = ChartFrame(bars,camera,CGSize(width:900,height:340),"Linear",oscillator:true)
            rotated.timeline = later.timeline
            XCTAssertEqual(rotated.point(a).x,rotated.width/2,accuracy:1e-5)
            camera.pan(-1e9,data:bars)
            XCTAssertTrue(frame(bars,camera).rows.isEmpty)
            camera.pan(0,data:bars)
            XCTAssertFalse(camera.detached)
            XCTAssertNil(camera.pin)
            XCTAssertEqual(frame(bars,camera).rows.last?.timestamp,bars.last?.timestamp)
        }
    }

    func testFutureSessionAndMonth() throws {
        let stock = try XCTUnwrap(SymbolCatalog.searchable.first { $0.exchange == "NASDAQ" })
        let iso = ISO8601DateFormatter()
        let start = try XCTUnwrap(iso.date(from:"2027-03-12T20:55:00Z"))
        let cash = PlanningClock(start,.m5,stock)
        XCTAssertEqual(iso.string(from:Date(timeIntervalSince1970:cash.time(1))),"2027-03-15T13:30:00Z")
        XCTAssertEqual(cash.index(cash.time(2.75)),2.75,accuracy:1e-6)
        let month = PlanningClock(try XCTUnwrap(iso.date(from:"2027-02-01T00:00:00Z")),.M1,SymbolCatalog.usd[0])
        XCTAssertEqual(iso.string(from:Date(timeIntervalSince1970:month.time(1))),"2027-03-01T00:00:00Z")
    }

    func testFingerAnchorAndLiveViewport() {
        let rows = sample(500)
        var v = Viewport()
        v.pan(40.25,data:rows)
        let first = frame(rows,v)
        let t = first.anchor(CGPoint(x:120,y:80),magnet:false).time
        v.zoom(2,from:0.3,to:0.4,data:rows)
        XCTAssertEqual(frame(rows,v).anchor(CGPoint(x:160,y:80),magnet:false).time,t,accuracy:0.00001)
        let later = frame(sample(510),v)
        XCTAssertEqual(later.anchor(CGPoint(x:160,y:80),magnet:false).time,t,accuracy:0.00001)
        let extended = [Candle(timestamp:Date(timeIntervalSince1970:-60),open:5,high:6,low:4,close:5,volume:1)] + rows
        XCTAssertEqual(frame(extended,v).anchor(CGPoint(x:160,y:80),magnet:false).time,t,accuracy:0.00001)
    }
    func testMagnetHitAndTranslation() {
        let f = frame(sample(500),Viewport())
        let p = CGPoint(x:100,y:150)
        let a = f.anchor(p,magnet:false)
        XCTAssertEqual(f.point(a).x,p.x,accuracy:1e-6)
        XCTAssertTrue([98,99,102,104].contains(f.anchor(p,magnet:true).price))
        let b = f.anchor(CGPoint(x:200,y:250),magnet:false)
        let d = DrawingObject(symbolID:"A",type:.trendLine,anchors:[a,b])
        XCTAssertTrue(d.hit(CGPoint(x:150,y:200),frame:f))
        XCTAssertFalse(d.hit(CGPoint(x:300,y:100),frame:f))
        let moved = d.translated(dx:20,dy:40,frame:f)
        XCTAssertEqual(f.point(moved[0]).x,120,accuracy:1e-6)
        XCTAssertEqual(f.point(moved[1]).y,290,accuracy:1e-6)
        XCTAssertEqual(Set(DrawingGroup.allCases.flatMap(\.tools)),Set(DrawingToolType.allCases))
    }
    func testUpgradeAndPersistInk() async throws {
        let store = LocalStore(namespace:UUID().uuidString)
        let a = DrawingAnchor(time:30,price:99,normalizedX:0.25,normalizedY:0.4)
        // Match the existing LocalStore ISO-8601 whole-second date representation.
        let old = DrawingObject(symbolID:"A",type:.horizontalLine,anchors:[a],
                                createdAt:Date(timeIntervalSince1970:60),updatedAt:Date(timeIntervalSince1970:90))
        var edited = try JSONDecoder().decode(DrawingObject.self,from:JSONEncoder().encode(old))
        XCTAssertNil(edited.inkStyle)
        edited.inkStyle = .dotted
        try await store.save([edited],key:"drawings",isCache:true)
        let saved = await store.load([DrawingObject].self,key:"drawings",isCache:true)
        XCTAssertEqual(saved,[edited])
        await store.clearCache()
    }
    func testReprojectionAcrossRotationAndInterval() {
        let rows = sample(500)
        let a = frame(rows,Viewport()).anchor(CGPoint(x:210,y:226),magnet:false)
        let five = rows.enumerated().compactMap { $0.offset % 5 == 0 ? $0.element : nil }
        let rotated = ChartFrame(five,Viewport(),CGSize(width:900,height:280),"Log",oscillator:true)
        let b = rotated.anchor(rotated.point(a),magnet:false)
        XCTAssertEqual(a.time,b.time,accuracy:1e-6)
        XCTAssertEqual(a.price,b.price,accuracy:1e-6)
    }
    func testViewportMathCost() {
        let rows = sample(40_000)
        measure {
            var v = Viewport()
            var checksum = 0.0
            for i in 0..<500 {
                v.pan(Double(i)*0.35,data:rows)
                checksum += frame(rows,v).origin
            }
            XCTAssertGreaterThan(checksum,0)
        }
    }
}
