import Foundation

// Published daily observations. The 1D chart renders a line. Longer buckets
// summarize only observations inside the interval.
actor DailyRates: MarketDataProvider {
    static let shared = DailyRates()
    let providerID = DataProviderID.official
    let freshness = DataFreshness.delayed
    typealias Table = [String:[Candle]]
    private var jobs = [String:(Date,Task<Table,Error>)]()

    func fetchCandles(symbol: MarketSymbol,timeframe: Timeframe,limit: Int) async throws -> [Candle] {
        guard symbol.daily,symbol.supports(timeframe) else { throw NetworkError.noData }
        let key = symbol.exchange
        if let job = jobs[key], job.0 < Date() { jobs.removeValue(forKey:key) }
        if jobs[key] == nil {
            jobs[key] = (Date().addingTimeInterval(3600),Task { try await Self.load(key) })
        }
        guard let job = jobs[key] else { throw NetworkError.noData }
        let table: Table
        do { table = try await job.1.value }
        catch {
            jobs[key] = (Date().addingTimeInterval(120),job.1)
            throw error
        }
        guard let rows = table[symbol.providerSymbol],!rows.isEmpty else { throw NetworkError.noData }
        return History.aggregate(rows,timeframe)
    }

    func fetchQuote(symbol: MarketSymbol) async throws -> MarketQuote {
        let rows = try await fetchCandles(symbol:symbol,timeframe:.d1,limit:2)
        guard let row = rows.last,let prev = rows.dropLast().last else { throw NetworkError.noData }
        return MarketQuote(symbolID:symbol.id,price:row.close,open:row.close,high:row.close,low:row.close,
            previousClose:prev.close,volume:0,timestamp:row.timestamp,freshness:.delayed)
    }

    static func load(_ source: String) async throws -> Table {
        var rows = [[String:String]]()
        if source == "US Treasury" {
            let year = Calendar(identifier:.gregorian).component(.year,from:Date())
            for y in [year,year-1] {
                let url = URL(string:"https://home.treasury.gov/resource-center/data-chart-center/interest-rates/pages/xml?data=daily_treasury_yield_curve&field_tdr_date_value=\(y)")!
                guard let bytes = try? await HTTPClient.shared.getData(url:url,headers:["Accept":"application/xml"]) else { continue }
                let reader = YieldReader()
                let parser = XMLParser(data:bytes)
                parser.delegate = reader
                if parser.parse() { rows += reader.rows }
            }
        } else {
            let url = URL(string:"https://www.bankofcanada.ca/valet/observations/CEER_BROADN,CEER_MCN,BD.CDN.10YR.DQ.YLD/json?recent=500")!
            let data = try await HTTPClient.shared.getData(url:url)
            guard let root = try JSONSerialization.jsonObject(with:data) as? [String:Any],
                  let list = root["observations"] as? [[String:Any]] else { throw NetworkError.noData }
            rows = list.map { raw in
                var row = raw.compactMapValues { ($0 as? [String:String])?["v"] }
                row["NEW_DATE"] = raw["d"] as? String
                return row
            }
        }
        let result = parse(rows)
        if result.isEmpty { throw NetworkError.noData }
        return result
    }

    static func parse(_ rows: [[String:String]]) -> Table {
        let df = DateFormatter()
        df.locale = Locale(identifier:"en_US_POSIX")
        df.timeZone = TimeZone(secondsFromGMT:0)
        df.dateFormat = "yyyy-MM-dd"
        var result = Table()
        for row in rows {
            guard let day = row["NEW_DATE"],let date = df.date(from:String(day.prefix(10))) else { continue }
            for symbol in SymbolCatalog.observations {
                let key = symbol.providerSymbol
                guard let raw = row[key],let v = Double(raw),v.isFinite,v > 0 else { continue }
                result[key,default:[]].append(Candle(timestamp:date,open:v,high:v,low:v,close:v,volume:0))
            }
        }
        return result.mapValues { History.merge([],$0) }
    }
}

final class YieldReader: NSObject, XMLParserDelegate {
    var rows = [[String:String]]()
    private var entry = [String:String]()
    private var content = ""
    func parser(_ parser: XMLParser,didStartElement elementName:String,namespaceURI:String?,qualifiedName:String?,attributes:[String:String]) {
        content = ""
        if elementName == "entry" { entry = [:] }
    }
    func parser(_ parser:XMLParser,foundCharacters string:String) { content += string }
    func parser(_ parser: XMLParser,didEndElement elementName:String,namespaceURI:String?,qualifiedName:String?) {
        if elementName.hasPrefix("d:") { entry[String(elementName.dropFirst(2))] = content.trimmingCharacters(in:.whitespacesAndNewlines) }
        if elementName == "entry" { rows.append(entry) }
    }
}
