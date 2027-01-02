import Foundation
import Vision
import ImageIO

struct ChartRequest: Sendable {
    let symbol: MarketSymbol
    let interval: Timeframe
    static func key(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }
    static func command(_ raw: String,selected: MarketSymbol,tf: Timeframe) -> Self? {
        let normalized = raw.replacingOccurrences(of:"ي",with:"ی").replacingOccurrences(of:"ك",with:"ک")
        var words = normalized.split(whereSeparator:\.isWhitespace).map(String.init)
        var period = tf
        if let last = words.last,let match = Timeframe.allCases.first(where:{$0.rawValue == last}) {
            period = match; words.removeLast()
        }
        var prompt = key(words.joined(separator:" "))
        for phrase in ["analyze","analyse","تحلیل","بررسی"] where prompt.hasPrefix(phrase) {
            prompt.removeFirst(phrase.count); break
        }
        for phrase in ["راتحلیلکن","تحلیلکن","رابررسیکن","راکن","کن"] where prompt.hasSuffix(phrase) {
            prompt.removeLast(phrase.count); break
        }
        if ["thischart","currentchart","ایننمودار","اینچارت","چارتفعلی","نمودارفعلی"].contains(prompt) {
            return Self(symbol:selected,interval:period)
        }
        let aliases = ["بیتکوین":"btc","اتریوم":"eth","سولانا":"sol","ریپل":"xrp","طلا":"xauusd","دوجکوین":"doge","apple":"aapl","nvidia":"nvda","tesla":"tsla"]
        let name = aliases[prompt] ?? prompt
        guard !name.isEmpty else { return nil }
        for s in [selected]+SymbolCatalog.searchable where [key(s.displayName),key(s.ticker),key(s.base)].contains(name) {
            return Self(symbol:s,interval:period)
        }
        return nil
    }
}

struct ChartScan: Sendable {
    var symbol: MarketSymbol?
    var period: Timeframe?
    var labels: [String]
    static func parse(_ text: [String],axis: [String]) -> Self {
        let tokens = text.flatMap { $0.split { $0.isWhitespace || "·:,|".contains($0) }.map(String.init) }
        let terms = Set(tokens.map(ChartRequest.key))
        let venue = ["coinbase","kraken"].filter { terms.contains($0) }
        let otherVenue = !terms.isDisjoint(with:["binance","bybit","bitstamp","okx","kucoin"])
        let possible = SymbolCatalog.searchable.filter { s in
            terms.contains(ChartRequest.key(s.ticker)) && (venue.isEmpty || venue.contains(s.exchange.lowercased()))
        }
        let ids = Set(possible.map { ChartRequest.key($0.ticker) })
        let periods = Timeframe.allCases.filter { tokens.contains($0.rawValue) }
        let labels = axis.filter { $0.range(of:#"^[0-9]{1,7}(,[0-9]{3})*\.[0-9]{1,9}$"#,options:.regularExpression) != nil }
        return Self(symbol:!otherVenue && ids.count == 1 && venue.count <= 1 ? possible.first:nil,period:periods.count == 1 ? periods.first:nil,labels:Array(labels.prefix(6)))
    }
    static func read(_ data: Data) async throws -> Self {
        guard let source = CGImageSourceCreateWithData(data as CFData,nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source,0,[
                kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceCreateThumbnailWithTransform:true,
                kCGImageSourceThumbnailMaxPixelSize:2100] as CFDictionary) else { throw CocoaError(.fileReadCorruptFile) }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try Task.checkCancellation()
        try VNImageRequestHandler(cgImage:image,options:[:]).perform([request])
        try Task.checkCancellation()
        var words = [String](),axis = [String]()
        for entry in request.results ?? [] {
            guard let candidate = entry.topCandidates(1).first,candidate.confidence >= 0.8 else { continue }
            words.append(candidate.string)
            if entry.boundingBox.midX > 0.80 { axis.append(candidate.string) }
        }
        return parse(words,axis:axis)
    }
}

struct ChartReading:Sendable {
    var text:String
    var trend:String?
    var momentum:String?
    var levels:[Double] = []
    var stamp:String = ""
    var hasGap = false
}

struct ChartResearch {
    static func report(symbol:MarketSymbol,tf:Timeframe,rows:[Candle],outputs:[IndicatorOutput] = [],english:Bool,now:Date = Date(),topic:ChartTopic? = nil) -> String {
        reading(symbol:symbol,tf:tf,rows:rows,outputs:outputs,english:english,now:now,topic:topic).text
    }
    static func reading(symbol: MarketSymbol,tf: Timeframe,rows: [Candle],outputs: [IndicatorOutput] = [],english: Bool,now: Date = Date(),topic:ChartTopic? = nil) -> ChartReading {
        func t(_ en: String,_ fa: String) -> String { english ? en:fa }
        let words = ChartNarrative(english:english,precision:symbol.pricePrecision)
        let header = words.isolate("\(symbol.exchange) · \(symbol.ticker) · \(tf.rawValue)")+"\n"
        if symbol.sampled { return ChartReading(text:header+t("Locally sampled quotes only. Full candles and volume unavailable.","تنها نمونه‌های قیمت موجود است. کندل کامل و حجم در دسترس نیست.")) }
        let boundary = History.bucket(now,tf)
        let bars = Array(rows.prefix(ChartFrame.lowerBound(rows,boundary.timeIntervalSince1970)).suffix(300))
        guard bars.count >= 55,let last = bars.last,
              zip(bars,bars.dropFirst()).allSatisfy({ $0.timestamp < $1.timestamp }),
              bars.allSatisfy({ $0.open.isFinite && $0.close.isFinite && $0.low.isFinite && $0.high.isFinite && $0.volume.isFinite && $0.volume >= 0 && $0.low <= min($0.open,$0.close) && max($0.open,$0.close) <= $0.high }) else {
            return ChartReading(text:header+t("Insufficient or inconsistent history. Need 55 closed bars.","اطلاعات کافی یا معتبر نیست. ۵۵ کندل بسته لازم است."))
        }
        let time = last.timestamp.formatted(date:.abbreviated,time:.standard)
        let stamp = header+t("Last closed bar opened ","زمان آغاز آخرین کندل بسته‌شده: ")+words.isolate(time+" · "+TimeZone.current.identifier)
        let stale = boundary.timeIntervalSince(last.timestamp) > tf.seconds*1.55
        if stale { return ChartReading(text:stamp+"\n"+t("Stale data or closed session. Refresh before analysis.","داده‌ها قدیمی است یا بازار بسته است. نخست داده‌ها را تازه کنید.")) }
        let gap = zip(bars.suffix(55),bars.suffix(54)).contains { $1.timestamp.timeIntervalSince($0.timestamp) > tf.seconds*1.55 }
        let closes = bars.map(\.close)
        let macd = TechnicalIndicators.macd(closes)
        guard let ema = TechnicalIndicators.ema(closes,period:20).last ?? nil,
              let slow = TechnicalIndicators.ema(closes,period:50).last ?? nil,
              let rsi = TechnicalIndicators.rsi(closes).last ?? nil,
              let m = macd.macd.last ?? nil,let signal = macd.signal.last ?? nil,[ema,slow,rsi,m,signal].allSatisfy({ $0.isFinite }) else { return ChartReading(text:stamp+"\n"+t("Indicators unavailable.","شاخص‌ها در دسترس نیست.")) }
        let prev = bars.dropLast().suffix(20)
        let high = prev.map(\.high).max()!,low = prev.map(\.low).min()!
        let old = bars.dropLast(21).suffix(20)
        let up = high > old.map(\.high).max()! && low > old.map(\.low).min()!
        let down = high < old.map(\.high).max()! && low < old.map(\.low).min()!
        let rising = last.close > ema && ema > slow
        let falling = last.close < ema && ema < slow
        let trend = rising ? t("Uptrend","صعودی") : falling ? t("Downtrend","نزولی") : t("Mixed","مختلط")
        let volume = prev.reduce(0.0) { $0+$1.volume }/20
        let multiple = volume > 0 && last.volume > 0 ? last.volume/volume:nil
        let score = closes.allSatisfy { $0 == last.close } ? 50:rsi
        var summary = words.answer(last:last,low:low,high:high,direction:rising ? 1:falling ? -1:0,
                                   structure:up ? 1:down ? -1:0,rsi:score,spread:m-signal,volume:multiple,
                                   topic:topic,gap:gap)
        if topic == .momentum {
            let averages = t("Exponential averages give newer prices more weight.","در میانگین نمایی، قیمت‌های تازه وزن بیشتری دارند.")
            let figures = String(format:"EMA 20 / 50   %.*f / %.*f",symbol.pricePrecision,ema,symbol.pricePrecision,slow)
            summary += "\n\n"+averages+"\n"+words.isolate(english ? figures:figures.replacingOccurrences(of:".",with:"٫"))
        }
        if topic == .momentum || topic == nil {
            for output in outputs.prefix(5) where output.type == .custom {
                guard let key = output.series.keys.sorted().first(where:{ $0 != "BUY" && $0 != "SELL" }),
                      let p = output.series[key]?.last(where:{abs($0.time-last.timestamp.timeIntervalSince1970)<0.5}),p.value.isFinite else { continue }
                let value = String(format:"%.6g",p.value)
                summary += "\n\n"+words.isolate(output.label+" · "+key+" "+(english ? value:value.replacingOccurrences(of:".",with:"٫")))
                break
            }
        }
        let momentum = words.isolate("RSI 14 · "+words.decimal(score))
        return ChartReading(text:stamp+"\n\n"+summary,trend:trend,momentum:momentum,levels:[low,high],stamp:stamp,hasGap:gap)
    }
}
