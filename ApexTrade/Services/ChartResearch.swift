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
    static func report(symbol:MarketSymbol,tf:Timeframe,rows:[Candle],outputs:[IndicatorOutput] = [],english:Bool,now:Date = Date()) -> String {
        reading(symbol:symbol,tf:tf,rows:rows,outputs:outputs,english:english,now:now).text
    }
    static func reading(symbol: MarketSymbol,tf: Timeframe,rows: [Candle],outputs: [IndicatorOutput] = [],english: Bool,now: Date = Date()) -> ChartReading {
        func t(_ en: String,_ fa: String) -> String { english ? en:fa }
        func number(_ value:String) -> String {
            guard !english else { return value }
            return value.replacingOccurrences(of:",",with:"٬").replacingOccurrences(of:".",with:"٫")
        }
        func price(_ value: Double) -> String { number(PriceFormatter.format(value,precision:symbol.pricePrecision)) }
        let header = "\(symbol.exchange) · \(symbol.ticker) · \(tf.rawValue)\n"
        if symbol.sampled { return ChartReading(text:header+t("Locally sampled quotes only. Full candles and volume unavailable.","تنها نمونه‌های قیمت موجود است. کندل کامل و حجم در دسترس نیست.")) }
        let boundary = History.bucket(now,tf)
        let bars = Array(rows.prefix(ChartFrame.lowerBound(rows,boundary.timeIntervalSince1970)).suffix(300))
        guard bars.count >= 55,let last = bars.last,
              zip(bars,bars.dropFirst()).allSatisfy({ $0.timestamp < $1.timestamp }),
              bars.allSatisfy({ $0.open.isFinite && $0.close.isFinite && $0.low.isFinite && $0.high.isFinite && $0.volume.isFinite && $0.volume >= 0 && $0.low <= min($0.open,$0.close) && max($0.open,$0.close) <= $0.high }) else {
            return ChartReading(text:header+t("Insufficient or inconsistent history. Need 55 closed bars.","اطلاعات کافی یا معتبر نیست. ۵۵ کندل بسته لازم است."))
        }
        let time = last.timestamp.formatted(date:.abbreviated,time:.standard)
        let stamp = header+t("Closed bars only · Last open ","فقط کندل‌های بسته‌شده؛ زمان آغاز آخرین کندل: ")+time+" · "+TimeZone.current.identifier
        let stale = boundary.timeIntervalSince(last.timestamp) > tf.seconds*1.55
        if stale { return ChartReading(text:stamp+"\n"+t("Stale data or closed session. Refresh before analysis.","داده‌ها قدیمی است یا بازار بسته است. نخست داده‌ها را تازه کنید.")) }
        let gap = zip(bars.suffix(55),bars.suffix(54)).contains { $1.timestamp.timeIntervalSince($0.timestamp) > tf.seconds*1.55 }
        let closes = bars.map(\.close)
        let macd = TechnicalIndicators.macd(closes)
        guard let ema = TechnicalIndicators.ema(closes,period:20).last ?? nil,
              let slow = TechnicalIndicators.ema(closes,period:50).last ?? nil,
              let rsi = TechnicalIndicators.rsi(closes).last ?? nil,
              let m = macd.macd.last ?? nil,let signal = macd.signal.last ?? nil,
              let summary = TechnicalAnalysisEngine.analyze(symbolID:symbol.id,timeframe:tf,candles:bars) else { return ChartReading(text:stamp+"\n"+t("Indicators unavailable.","شاخص‌ها در دسترس نیست.")) }
        let prev = bars.dropLast().suffix(20)
        let high = prev.map(\.high).max()!,low = prev.map(\.low).min()!
        let old = bars.dropLast(21).suffix(20)
        let up = high > old.map(\.high).max()! && low > old.map(\.low).min()!
        let down = high < old.map(\.high).max()! && low < old.map(\.low).min()!
        let rising = last.close > ema && ema > slow
        let falling = last.close < ema && ema < slow
        let trend = rising ? t("Uptrend","صعودی") : falling ? t("Downtrend","نزولی") : t("Mixed","مختلط")
        let structure = up ? t("Higher highs and lows","سقف و کف بالاتر") : down ? t("Lower highs and lows","سقف و کف پایین‌تر") : t("Overlapping ranges","محدوده‌های هم‌پوشان")
        let test: String
        if last.close > high { test = t("Close above resistance","بسته شدن بالای مقاومت") }
        else if last.close < low { test = t("Close below support","بسته شدن زیر حمایت") }
        else if last.high > high || last.low < low { test = t("Possible rejection back into range","احتمال رد قیمت و برگشت به محدوده") }
        else { test = t("Inside prior range","داخل محدودهٔ قبلی") }
        let volume = prev.reduce(0.0) { $0+$1.volume }/20
        let ratio = volume > 0 && last.volume > 0 ? String(format:"%.2f×",last.volume/volume) : t("Unavailable","ناموجود")
        let momentum = number(String(format:"RSI 14 · %.1f",rsi))
        let reason = rising ? t("Close above EMA20, with EMA20 above EMA50.","قیمت بالاتر از میانگین ۲۰ دوره بسته شد و این میانگین بالاتر از میانگین ۵۰ دوره است.") :
            falling ? t("Close below EMA20, with EMA20 below EMA50.","قیمت پایین‌تر از میانگین ۲۰ دوره بسته شد و این میانگین پایین‌تر از میانگین ۵۰ دوره است.") :
            t("Price and the two averages do not agree.","قیمت و هر دو میانگین یک جهت را نشان نمی‌دهند.")
        var lines = [stamp]
        if gap { lines.append(t("Gaps or session breaks. Only available candles were used.","در داده‌ها وقفه است؛ تنها کندل‌های موجود بررسی شده‌اند.")) }
        lines.append(t("Trend · ","روند: ")+trend+" · "+price(last.close)+"\n"+reason+"\n"+t("Structure · ","ساختار: ")+structure)
        lines.append(t("Support and resistance\n","حمایت و مقاومت:\n")+t("Low ","کف ")+price(low)+t(" · high "," و سقف ")+price(high)+"\n"+t("These bound the previous 20 candles. A wick alone does not confirm a break.","این دو سطح، مرز حرکت قیمت در ۲۰ کندل پیشین‌اند. عبور سایه به تنهایی شکست را تأیید نمی‌کند.")+"\n"+test)
        let push = rsi > 55 ? t("Recent gains dominate.","قدرت افزایش قیمت بیشتر بوده است.") : rsi < 45 ? t("Recent losses dominate.","فشار فروش بیشتر بوده است.") : t("Momentum is balanced.","قدرت خرید و فروش نزدیک به هم است.")
        var facts = [t("Momentum and volume","شتاب و حجم:"),momentum+" · "+push,
                     t("Volume vs prior 20 · ","حجم در مقایسه با میانگین ۲۰ کندل پیشین: ")+number(ratio),
                     "EMA 20/50   "+price(ema)+" / "+price(slow),
                     number(String(format:"MACD / Signal   %.5g / %.5g",m,signal))]
        for output in outputs.prefix(5) {
            guard let key = output.series.keys.sorted().first,let p = output.series[key]?.last(where:{abs($0.time-last.timestamp.timeIntervalSince1970)<0.5}) else { continue }
            facts.append(output.label+" · "+key+" "+number(String(format:"%.6g",p.value)))
        }
        lines.append(facts.joined(separator:"\n"))
        lines.append(t("Scenarios · Bullish\nCloses above ","حالت احتمالی صعودی:\nاگر قیمت بالاتر از ")+price(high)+t(" would clear the prior ceiling. A close back below invalidates the break."," بسته شود، از سقف پیشین گذشته است؛ بسته‌شدن دوباره زیر این سطح، شکست را بی‌اعتبار می‌کند."))
        lines.append(t("Bearish\nCloses below ","حالت احتمالی نزولی:\nاگر قیمت پایین‌تر از ")+price(low)+t(" would break the prior floor. A close back above invalidates the break."," بسته شود، حمایت پیشین شکسته است؛ بسته‌شدن دوباره بالای این سطح، شکست را بی‌اعتبار می‌کند."))
        lines.append(t("Conclusion · ","نتیجه: ")+trend+t(". Positive / negative readings · ","؛ نشانه‌های مثبت و منفی: ")+"\(summary.buyCount) / \(summary.sellCount)\n"+t("The forming candle can change. Neither scenario is certain.","کندل باز هنوز تغییر می‌کند؛ هیچ‌یک از این دو حالت قطعی نیست."))
        return ChartReading(text:lines.joined(separator:"\n\n"),trend:trend,momentum:momentum,levels:[low,high],stamp:stamp,hasGap:gap)
    }
}
