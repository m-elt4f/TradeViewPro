import Foundation

struct Bulletin: Identifiable, Sendable {
    let title, detail, source: String
    let date: Date
    let link: URL
    var importance = ""
    var id: String { source + title + String(date.timeIntervalSince1970) }
    func matches(_ symbol: MarketSymbol) -> Bool {
        let text = (title+" "+detail).lowercased()
        let tokens = Set(text.split { !$0.isLetter && !$0.isNumber }.map(String.init))
        let name = symbol.displayName.lowercased()
        let aliases = ["AAPL":"apple","NVDA":"nvidia","MSFT":"microsoft","AMZN":"amazon","TSLA":"tesla","GOOGL":"alphabet","XAU/USD":"gold","XAG/USD":"silver","WTI/USD":"oil","SPX":"s&p 500","DJI":"dow jones","NDX":"nasdaq"]
        if let alias = aliases[symbol.ticker],text.contains(alias) { return true }
        if symbol.assetClass == .forex { return symbol.ticker.lowercased().split(separator:"/").contains { tokens.contains(String($0)) } }
        return tokens.contains((symbol.isCrypto ? symbol.base : symbol.ticker).lowercased()) || text.contains(name)
    }
    static func impact(_ name: String) -> String {
        ["gross domestic","income and outlays","consumer price","employment situation","retail","gdp","inflation","fomc"].contains { name.lowercased().contains($0) } ? "High" : "Standard"
    }
}

enum DeskSource: String, CaseIterable, Sendable {
    case crypto = "CryptoSlate", sec = "SEC", economy = "BEA news", fed = "Federal Reserve", releases = "Census releases", census = "Census", bea = "BEA", bls = "BLS"
    var calendar: Bool { self == .census || self == .releases || self == .bea || self == .bls }
    var address: String {
        switch self {
        case .crypto: return "https://cryptoslate.com/feed/"
        case .economy: return "https://www.bea.gov/news/rss.xml"
        case .sec: return "https://www.sec.gov/news/pressreleases.rss"
        case .fed: return "https://www.federalreserve.gov/feeds/press_all.xml"
        case .census: return "https://www.census.gov/economic-indicators/calendar-listview.html"
        case .releases: return "https://www.census.gov/economic-indicators/indicator.xml"
        case .bea: return "https://www.bea.gov/news/schedule/ics/online-calendar-subscription.ics"
        case .bls: return "https://www.bls.gov/schedule/news_release/bls.ics"
        }
    }
    static func clean(_ s: String) -> String {
        var value = s.replacingOccurrences(of:"<[^>]+>",with:" ",options:.regularExpression)
        for (a,b) in [("&amp;","&"),("&#039;","'"),("&quot;","\""),("&nbsp;"," "),("&#8217;","’"),("\\,",",")] {
            value = value.replacingOccurrences(of:a,with:b)
        }
        if let regex = try? NSRegularExpression(pattern:"&#([0-9]+);") {
            for m in regex.matches(in:value,range:NSRange(value.startIndex...,in:value)).reversed() {
                guard let r = Range(m.range(at:1),in:value),let all = Range(m.range,in:value),let n = UInt32(value[r]),let u = UnicodeScalar(n) else { continue }
                value.replaceSubrange(all,with:String(u))
            }
        }
        return value.split(whereSeparator:\.isWhitespace).joined(separator:" ")
    }
    static func formatter(_ pattern: String, _ zone: String = "America/New_York") -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX"); f.timeZone = TimeZone(identifier:zone); f.dateFormat = pattern
        return f
    }
    func parse(_ data: Data) throws -> [Bulletin] {
        let s = String(decoding:data,as:UTF8.self)
        var rows = [Bulletin]()
        if self == .bea || self == .bls {
            let url = URL(string:self == .bea ? "https://www.bea.gov/news/schedule" : "https://www.bls.gov/schedule/")!
            let local = Self.formatter("yyyyMMdd'T'HHmmss")
            let utc = Self.formatter("yyyyMMdd'T'HHmmss'Z'","UTC")
            for block in s.replacingOccurrences(of:"\r",with:"").replacingOccurrences(of:"\n ",with:"").components(separatedBy:"BEGIN:VEVENT").dropFirst() {
                let lines = block.components(separatedBy:"\n")
                guard !lines.contains("STATUS:CANCELLED"),let start = lines.first(where:{$0.hasPrefix("DTSTART")}),
                      let stamp = start.components(separatedBy:":").last,
                      let date = (stamp.hasSuffix("Z") ? utc : local).date(from:stamp),
                      let name = lines.first(where:{$0.hasPrefix("SUMMARY:")}) else { continue }
                let title = Self.clean(String(name.dropFirst(8)))
                rows.append(Bulletin(title:title,detail:"",source:rawValue,date:date,link:url,importance:Bulletin.impact(title)))
            }
        } else if self == .census {
            let f = Self.formatter("yyyyMMddHHmm")
            for row in s.components(separatedBy:"</tr>") {
                guard let key = row.range(of:"sorttable_customkey=\""),let a = row.range(of:"<a href=\"",options:.backwards,range:row.startIndex..<key.lowerBound),
                      let end = row[a.upperBound...].range(of:"</a>"),
                      let date = f.date(from:String(row[key.upperBound...].prefix(12))) else { continue }
                let link = String(row[a.upperBound...].prefix { $0 != "\"" })
                guard let url = URL(string:link,relativeTo:URL(string:address))?.absoluteURL,url.scheme == "https" else { continue }
                let title = Self.clean(String(row[a.lowerBound..<end.lowerBound]))
                rows.append(Bulletin(title:title,detail:"",source:rawValue,date:date,link:url,importance:Bulletin.impact(title)))
            }
        } else {
            let reader = NewsReader(source:self)
            let parser = XMLParser(data:data)
            parser.delegate = reader
            guard parser.parse() else { throw URLError(.cannotParseResponse) }
            rows = reader.items
        }
        guard !rows.isEmpty else { throw URLError(.cannotParseResponse) }
        return rows
    }
}

final class NewsReader: NSObject, XMLParserDelegate {
    let source: DeskSource
    init(source: DeskSource) { self.source = source }
    var items = [Bulletin]()
    private let format = DeskSource.formatter("EEE, d MMM yyyy HH:mm:ss Z")
    private var fields = [String:String]()
    private var key = ""
    func parser(_ parser: XMLParser,didStartElement elementName: String,namespaceURI: String?,qualifiedName: String?,attributes: [String:String]) {
        if elementName == "item" { fields = [:] }
        key = elementName
    }
    func parser(_ parser: XMLParser,foundCharacters string: String) {
        if ["title","description","link","pubDate"].contains(key) { fields[key,default:""] += string }
    }
    func parser(_ parser: XMLParser,foundCDATA data: Data) { self.parser(parser,foundCharacters:String(decoding:data,as:UTF8.self)) }
    func parser(_ parser: XMLParser,didEndElement name: String,namespaceURI: String?,qualifiedName: String?) {
        key = ""
        guard name == "item",let title = fields["title"],let link = fields["link"],let stamp = fields["pubDate"],
              let url = URL(string:DeskSource.clean(link)),url.scheme == "https",url.host != nil,
              let date = format.date(from:DeskSource.clean(stamp).replacingOccurrences(of:" EST",with:" -0500").replacingOccurrences(of:" EDT",with:" -0400").replacingOccurrences(of:" GMT",with:" +0000")) else { return }
        let raw = DeskSource.clean(fields["description"] ?? "")
        let sentences = raw.components(separatedBy:". ")
        var detail = sentences.first ?? ""
        if detail.count < 105 && sentences.count > 1 { detail += ". "+sentences[1] }
        if detail.count < raw.count && !detail.hasSuffix(".") { detail += "." }
        if source == .releases { detail = raw }
        if detail.count > 420 { detail = String(detail.prefix(418))+"…" }
        let report = source == .releases
        items.append(Bulletin(title:DeskSource.clean(title),detail:detail,source:source.rawValue,date:date,link:url,importance:report ? Bulletin.impact(title):""))
    }
}

actor DeskService {
    static let shared = DeskService()
    private var cache = [DeskSource:(Date,[Bulletin])]()
    func load(_ source: DeskSource) async -> ([Bulletin],Bool) {
        if let (date,items) = cache[source],date.timeIntervalSinceNow > (source == .economy ? -1080 : -600) { return (items,true) }
        do {
            let bytes = try await Self.get(URL(string:source.address)!)
            let rows = try source.parse(bytes)
            cache[source] = (Date(),rows)
            return (rows,true)
        } catch { return (cache[source]?.1 ?? [],false) }
    }
    static func get(_ url: URL) async throws -> Data {
        let (data,response) = try await URLSession.shared.data(for:URLRequest(url:url,timeoutInterval:12))
        guard (response as? HTTPURLResponse)?.statusCode == 200,data.count < 5_000_000 else { throw URLError(.badServerResponse) }
        return data
    }
    private var translations = [String:String]()
    static func dari(_ bytes: Data) throws -> String {
        struct Match: Decodable { let target,translation: String }
        struct Reply: Decodable { let matches: [Match]; let responseStatus: Int }
        let reply = try JSONDecoder().decode(Reply.self,from:bytes)
        guard reply.responseStatus == 200,let match = reply.matches.first(where:{$0.target.lowercased() == "prs-af"}),
              match.translation.unicodeScalars.contains(where:{ (0x600...0x6ff).contains($0.value) }) else { throw URLError(.cannotDecodeContentData) }
        return match.translation
    }
    func translate(_ text: String) async throws -> String {
        if let saved = translations[text] { return saved }
        var parts = [String]()
        for word in text.split(whereSeparator:\.isWhitespace) {
            if parts.isEmpty || (parts.last?.utf8.count ?? 0)+word.utf8.count+1 > 490 { parts.append(String(word)) }
            else { parts[parts.count-1] += " "+word }
        }
        var result = [String]()
        for part in parts {
            var c = URLComponents(string:"https://api.mymemory.translated.net/get")!
            c.queryItems = [URLQueryItem(name:"q",value:part),URLQueryItem(name:"langpair",value:"en|prs")]
            guard let url = c.url,part.utf8.count <= 500 else { throw URLError(.badURL) }
            result.append(try Self.dari(await Self.get(url)))
        }
        let value = result.joined(separator:" ")
        if translations.count >= 100 { translations.removeAll() }
        translations[text] = value
        return value
    }
}
