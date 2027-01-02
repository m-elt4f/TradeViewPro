import SwiftUI

struct MarketDay {
    let zone: TimeZone
    let hours: Range<Double>?
    let title: String
    let next: Date?
    let open: Bool?
    static let holidays: Set<Int> = [
        20260101,20260119,20260216,20260403,20260525,20260619,20260703,20260907,20261126,20261225,
        20270101,20270118,20270215,20270326,20270531,20270618,20270705,20270906,20271125,20271224,
        20280117,20280221,20280414,20280529,20280619,20280704,20280904,20281123,20281225,
        20290101,20290115,20290219,20290330,20290528,20290619,20290704,20290903,20291122,20291225]
    static let early: Set<Int> = [20261127,20261224,20271126,20280703,20281124,20290703,20291123,20291224]
    static func session(_ symbol: MarketSymbol,_ now: Date,_ status: String? = nil) -> Self {
        let utc = TimeZone(secondsFromGMT:0)!
        if symbol.streams {
            return Self(zone:utc,hours:0..<24,title:status == "online" ? "Open · 24/7" : "24/7 · "+(status ?? "Status unverified"),next:nil,open:status == "online" ? true : (status == "offline" ? false : nil))
        }
        if symbol.sampled { return Self(zone:utc,hours:nil,title:"Sampled USD quotes · Session unverified",next:nil,open:nil) }
        if symbol.daily {
            return Self(zone:TimeZone(identifier:"America/New_York")!,hours:nil,title:"Daily publication · No trading session",next:nil,open:nil)
        }
        if symbol.assetClass == .currencyIndex || (symbol.assetClass == .index && symbol.exchange != "INDEX") {
            let zones = ["Tokyo":"Asia/Tokyo","Hong Kong":"Asia/Hong_Kong","London":"Europe/London","Frankfurt":"Europe/Berlin","Paris":"Europe/Paris","ICE":"America/New_York"]
            return Self(zone:TimeZone(identifier:zones[symbol.exchange] ?? "UTC") ?? utc,hours:nil,title:status ?? "Schedule unverified",next:nil,open:status.map { $0 == "open" })
        }
        guard ["NASDAQ","NYSE","INDEX"].contains(symbol.exchange) else {
            let zone = TimeZone(identifier:"Australia/Sydney") ?? utc
            let flag: Bool? = status == "open" ? true : (status == "closed" ? false : nil)
            return Self(zone:zone,hours:0..<24,title:"OTC · "+(status ?? "Status unverified"),next:nil,open:flag)
        }
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = TimeZone(identifier:"America/New_York")!
        let day = cal.startOfDay(for:now)
        var today: Range<Double>?
        for i in 0...8 {
            guard let date = cal.date(byAdding:.day,value:i,to:day) else { break }
            let year = cal.component(.year,from:date)
            guard (2026...2029).contains(year) else { break }
            let key = year*10000 + cal.component(.month,from:date)*100 + cal.component(.day,from:date)
            if cal.isDateInWeekend(date) || holidays.contains(key) { continue }
            let hour = early.contains(key) ? 13 : 16
            let start = cal.date(bySettingHour:9,minute:30,second:0,of:date)!
            let end = cal.date(bySettingHour:hour,minute:0,second:0,of:date)!
            if i == 0 { today = 9.5..<Double(hour) }
            if now >= end { continue }
            let open = now >= start
            return Self(zone:cal.timeZone,hours:today,title:open ? "Regular session open":"Regular session closed",next:open ? end:start,open:open)
        }
        return Self(zone:cal.timeZone,hours:today,title:"Calendar boundary",next:nil,open:nil)
    }
}

actor ProductStatus {
    static let shared = ProductStatus()
    struct Product: Decodable {
        let id,altname: String?
        let status: String
        let trading_disabled,cancel_only,post_only,limit_only,auction_mode: Bool?
        var state: String {
            if trading_disabled == true { return "offline" }
            if cancel_only == true { return "Cancel only" }
            if post_only == true || limit_only == true || auction_mode == true { return "Restricted" }
            return status
        }
    }
    private var pending = [DataProviderID:Task<[String:String],Never>]()
    private var expires = [DataProviderID:Date]()
    func quoteState(_ symbol: MarketSymbol) async -> String? {
        struct StateFlag: Decodable { let is_market_open: Bool }
        guard let key = APIConfiguration.apiKey(for:.twelveData),
              var c = URLComponents(string:"https://api.twelvedata.com/quote") else { return nil }
        c.queryItems = [URLQueryItem(name:"symbol",value:symbol.providerSymbol),URLQueryItem(name:"apikey",value:key)]
        guard let url = c.url,let flag = try? await HTTPClient.shared.getJSON(StateFlag.self,url:url) else { return nil }
        return flag.is_market_open ? "open":"closed"
    }
    func read(_ symbol: MarketSymbol) async -> String? {
        let venue = symbol.provider
        let coin = venue == .coinbase
        if (expires[venue] ?? .distantPast) < Date() {
            expires[venue] = Date().addingTimeInterval(50)
            pending[venue] = Task {
                do {
                    let url = coin ? "https://api.exchange.coinbase.com/products":"https://api.kraken.com/0/public/AssetPairs"
                    let data = try await DeskService.get(URL(string:url)!)
                    let decoder = JSONDecoder()
                    struct Book: Decodable { let result: [String:Product] }
                    let rows = coin ? try decoder.decode([Product].self,from:data) : Array(try decoder.decode(Book.self,from:data).result.values)
                    var result = [String:String]()
                    for item in rows { if let key = item.id ?? item.altname { result[key] = item.state } }
                    return result
                } catch { return [:] }
            }
        }
        let states = await pending[venue]?.value
        return states?[coin ? symbol.providerSymbol : symbol.krakenPair]
    }
}

struct SessionBadge: View {
    let symbol: MarketSymbol
    var compact = false
    @State private var showing = false
    @State private var status: String?
    var body: some View {
        TimelineView(.periodic(from:.now,by:30)) { tick in
            let s = MarketDay.session(symbol,tick.date,status)
            Button { showing = true } label: {
                Image(systemName:s.open == nil ? "clock.badge.questionmark":"clock.fill")
                    .foregroundStyle(s.open == true ? Color.green : s.open == false ? Color.orange : Color.secondary)
                    .font(compact ? .caption : .body).frame(width:compact ? 22:32,height:compact ? 22:40).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(s.title).accessibilityIdentifier("chart.session")
        }
        .task(id:symbol.id) {
            status = nil
            guard symbol.streams else { return }
            while !Task.isCancelled {
                let state = await ProductStatus.shared.read(symbol)
                guard !Task.isCancelled else { return }
                status = state
                try? await Task.sleep(for:.seconds(60))
            }
        }
        .task(id:showing) {
            guard showing,symbol.provider == .twelveData else { return }
            while !Task.isCancelled {
                let state = await ProductStatus.shared.quoteState(symbol)
                guard !Task.isCancelled else { return }
                status = state
                try? await Task.sleep(for:.seconds(180))
            }
        }
        .sheet(isPresented:$showing) {
            TimelineView(.periodic(from:.now,by:1)) { tick in
                let s = MarketDay.session(symbol,tick.date,status)
                let local = tick.date.formatted(Date.FormatStyle(date:.abbreviated,time:.standard,timeZone:s.zone))
                let parts = Calendar.current.dateComponents(in:s.zone,from:tick.date)
                let h = Double(parts.hour ?? 0)+Double(parts.minute ?? 0)/60
                ScrollView {
                    VStack(alignment:.leading,spacing:18) {
                        HStack {
                            Text(symbol.ticker+" · "+symbol.exchange).font(.headline)
                            Spacer()
                            Button("Done") { showing = false }
                        }
                        Text(symbol.source+" · "+symbol.quoteCurrency).font(.caption)
                        Text(s.title).font(.title2.bold()).foregroundStyle(s.open == true ? LiquidGlassTheme.bullish:Color.primary)
                        Text(s.zone.identifier+" · "+local).font(.subheadline.monospacedDigit())
                        if !symbol.streams,let status {
                            Text("Twelve Data quote · "+status).font(.subheadline.bold())
                        }
                        if let next = s.next {
                            Text((s.open == true ? "Closes in ":"Opens in ")+Duration.seconds(max(0,next.timeIntervalSince(tick.date))).formatted(.time(pattern:.hourMinuteSecond))).monospacedDigit()
                            Text(next.formatted(Date.FormatStyle(date:.complete,time:.shortened,timeZone:s.zone))).font(.caption)
                        }
                        GeometryReader { geo in
                            let w = geo.size.width/24
                            ZStack(alignment:.leading) {
                                Capsule().fill(.secondary.opacity(0.2))
                                if let range = s.hours {
                                    Capsule().fill(.teal.gradient).frame(width:w*(range.upperBound-range.lowerBound)).offset(x:w*range.lowerBound)
                                }
                                Capsule().fill(.primary).frame(width:3,height:26).offset(x:w*h)
                            }.frame(height:12)
                        }.frame(height:16)
                        HStack { ForEach([0,6,12,18,24],id:\.self) { n in
                            if n > 0 { Spacer() }
                            Text(String(format:"%02d",n))
                        }}.font(.caption.monospacedDigit())
                        Text(symbol.sampled ? "Prices observed while the app runs. No exchange volume, historical backfill or verified market hours. Timestamps indicate provider updates." : symbol.daily ? "Daily observations only. Weekly and monthly ranges summarize published values. No intraday extremes or volume." : symbol.streams ? "Continuous schedule. Midnight UTC is a daily candle rollover. Product status checks every minute and may change during maintenance." : s.next == nil ? "No verified next transition. Trading availability varies by venue." : "Regular US cash session · Scheduled hours only. Excludes extended trading and unexpected halts.").font(.footnote).foregroundStyle(.secondary)
                    }.padding(24)
                }
            }.lineLimit(nil).deskSurface().presentationDetents([.medium,.large]).presentationBackground(.ultraThinMaterial).presentationDragIndicator(.visible)
        }
    }
}
