import XCTest
@testable import ApexTrade

final class Beta4Tests: XCTestCase {
    func testTradingCalendar() throws {
        let stock = try XCTUnwrap(SymbolCatalog.searchable.first { $0.ticker == "AAPL" })
        let iso = ISO8601DateFormatter()
        func day(_ date: String) -> MarketDay { MarketDay.session(stock,iso.date(from:date)!) }
        XCTAssertEqual(day("2027-01-01T16:00:00Z").next,iso.date(from:"2027-01-04T14:30:00Z"))
        XCTAssertEqual(day("2027-03-13T15:00:00Z").next,iso.date(from:"2027-03-15T13:30:00Z"))
        XCTAssertEqual(day("2027-03-26T15:00:00Z").open,false)
        XCTAssertEqual(day("2027-11-26T16:00:00Z").next,iso.date(from:"2027-11-26T18:00:00Z"))
        XCTAssertNil(day("2030-06-01T13:30:00Z").next)
        let btc = SymbolCatalog.usd[0]
        XCTAssertEqual(MarketDay.session(btc,Date(),"online").open,true)
        XCTAssertNil(MarketDay.session(btc,Date(),"online").next)
        XCTAssertNil(MarketDay.session(btc,Date()).open)
        XCTAssertEqual(MarketDay.session(btc,Date(),"offline").open,false)
    }
    func testCalendarAndFailures() throws {
        let ics = "BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nSUMMARY:Gross Domestic Product\r\nDTSTART;VALUE=DATE-TIME:20270107T133000Z\r\nEND:VEVENT\r\nEND:VCALENDAR"
        let rows = try DeskSource.bea.parse(Data(ics.utf8))
        XCTAssertEqual(rows.first?.importance,"High")
        let html = #"<tr><td><a href="/econ">GDP</a></td><td sorttable_customkey="202701070830">Jan</td></tr>"#
        XCTAssertEqual(try DeskSource.census.parse(Data(html.utf8)).first?.date,rows.first?.date)
        for source in DeskSource.allCases { XCTAssertThrowsError(try source.parse(Data("<html>Unavailable</html>".utf8))) }
    }
    func testRSSAndLanguageGuard() throws {
        let xml = "<rss><channel><item><title>Bitcoin</title><description><![CDATA[<p>BTC</p>]]></description><link>https://example.org/</link><pubDate>Thu, 31 Dec 2026 18:01:03 +0000</pubDate></item></channel></rss>"
        let item = try XCTUnwrap(DeskSource.crypto.parse(Data(xml.utf8)).first)
        XCTAssertTrue(item.matches(SymbolCatalog.usd[0]))
        XCTAssertEqual(item.detail,"BTC")
        let answer = #"{"responseStatus":200,"matches":[{"target":"prs-AF","translation":"اخبار بازار"}]}"#
        XCTAssertEqual(try DeskService.dari(Data(answer.utf8)),"اخبار بازار")
        XCTAssertThrowsError(try DeskService.dari(Data(answer.replacingOccurrences(of:"prs-AF",with:"fa-IR").utf8)))
        XCTAssertThrowsError(try DeskService.dari(Data()))
    }
    func testSourceCoverage() async throws {
        var news = 0,events = 0
        await withTaskGroup(of:(DeskSource,Int).self) { group in
            for source in DeskSource.allCases {
                group.addTask {
                    let (rows,_) = await DeskService.shared.load(source)
                    return (source,rows.filter { source.calendar ? $0.date > Date() : $0.date < Date() }.count)
                }
            }
            for await (source,count) in group {
                print("Desk probe",source.rawValue,count)
                if source.calendar { events += count } else { news += count }
            }
        }
        if news == 0 || events == 0 { throw XCTSkip("Live public feed unavailable on runner") }
        XCTAssertGreaterThan(events,0)
        XCTAssertGreaterThan(news,0)
    }
    func testMeasurementsAndRoundTrip() throws {
        let rows = [Candle(timestamp:Date(timeIntervalSince1970:0),open:10,high:11,low:9,close:10,volume:1),
                    Candle(timestamp:Date(timeIntervalSince1970:60),open:14,high:15,low:13,close:14,volume:3)]
        XCTAssertEqual(Study.vwap(rows[...],visible:0..<2).last?.1,13)
        XCTAssertEqual(Study.profile(rows[...])?.2.reduce(0,+),4)
        XCTAssertNil(Study.profile(rows[0..<0]))
        let f = ChartFrame(rows,Viewport(),CGSize(width:400,height:500),"Linear",oscillator:false)
        XCTAssertEqual(f.analysis.curve(rows[...],f).last?.1,13)
        XCTAssertEqual(f.analysis.curve(rows[1...],f).last?.1,14)
        XCTAssertEqual(f.analysis.profile(rows[...],rows)?.2.reduce(0,+),4)
        let pts = [CGPoint(x:80,y:150),CGPoint(x:242,y:200),CGPoint(x:200,y:140)]
        XCTAssertEqual(Set(DrawingGroup.measures.tools).count,12)
        for tool in DrawingGroup.measures.tools {
            let d = DrawingObject(symbolID:"BTC",type:tool,anchors:pts.prefix(tool.requiredAnchorCount).map { f.anchor($0,magnet:false) })
            let decoded = try JSONDecoder().decode(DrawingObject.self,from:JSONEncoder().encode(d))
            XCTAssertEqual(d,decoded)
            XCTAssertTrue(decoded.hit(pts[0],frame:f))
            XCTAssertEqual(d.translated(dx:10,dy:12,frame:f).count,d.anchors.count)
        }
    }
}
