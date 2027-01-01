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
