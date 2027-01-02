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

struct ChartResearch {
    static func report(symbol: MarketSymbol,tf: Timeframe,rows: [Candle],outputs: [IndicatorOutput] = [],english: Bool,now: Date = Date()) -> String {
        func t(_ en: String,_ fa: String) -> String { english ? en:fa }
        func price(_ value: Double) -> String { PriceFormatter.format(value,precision:symbol.pricePrecision) }
        let header = "\(symbol.exchange) · \(symbol.ticker) · \(tf.rawValue)\n"
        if symbol.sampled { return header+t("Locally sampled quotes only. Full candles and volume unavailable.","تنها نمونه‌های قیمت موجود است. کندل کامل و حجم در دسترس نیست.") }
        let boundary = History.bucket(now,tf)
        let bars = rows.suffix(300).filter { $0.timestamp < boundary }
        guard bars.count >= 55,let last = bars.last,
              zip(bars,bars.dropFirst()).allSatisfy({ $0.timestamp < $1.timestamp }),
              bars.allSatisfy({ $0.open.isFinite && $0.close.isFinite && $0.low.isFinite && $0.high.isFinite && $0.volume.isFinite && $0.volume >= 0 && $0.low <= min($0.open,$0.close) && max($0.open,$0.close) <= $0.high }) else {
            return header+t("Insufficient or inconsistent history. Need 55 closed bars.","اطلاعات کافی یا معتبر نیست. ۵۵ کندل بسته لازم است.")
        }
        let time = last.timestamp.formatted(date:.abbreviated,time:.standard)
        let stamp = header+t("Last closed bar started ","آغاز آخرین کندل بسته ")+time+" · "+TimeZone.current.identifier+"\n"
        let stale = boundary.timeIntervalSince(last.timestamp) > tf.seconds*1.55
        if stale { return stamp+t("Stale data or closed session. Refresh before analysis.","داده‌ها قدیمی است یا بازار بسته است. نخست داده‌ها را تازه کنید.") }
        let gap = zip(bars.suffix(55),bars.suffix(54)).contains { $1.timestamp.timeIntervalSince($0.timestamp) > tf.seconds*1.55 }
        let closes = bars.map(\.close)
        let macd = TechnicalIndicators.macd(closes)
        guard let ema = TechnicalIndicators.ema(closes,period:20).last ?? nil,
              let slow = TechnicalIndicators.ema(closes,period:50).last ?? nil,
              let rsi = TechnicalIndicators.rsi(closes).last ?? nil,
              let m = macd.macd.last ?? nil,let signal = macd.signal.last ?? nil,
              let summary = TechnicalAnalysisEngine.analyze(symbolID:symbol.id,timeframe:tf,candles:bars) else { return stamp+t("Indicators unavailable.","شاخص‌ها در دسترس نیست.") }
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
        var lines = [stamp]
        if gap { lines.append(t("Gaps or session breaks detected. Readings use available bars only.","وقفه در داده‌ها یا ساعات بازار وجود دارد. محاسبه بر اساس کندل‌های موجود است.")) }
        lines.append(t("Observed · ","مشاهدات · ")+trend+" · "+price(last.close))
        lines.append(t("Structure · ","ساختار · ")+structure)
        lines.append(t("Support / resistance (20 bars) · ","حمایت / مقاومت (۲۰ کندل) · ")+price(low)+" / "+price(high))
        lines.append(t("Volume vs 20-bar mean · ","حجم نسبت به میانگین ۲۰ کندل · ")+ratio)
        lines.append("EMA 20/50  "+price(ema)+" / "+price(slow))
        lines.append(String(format:"RSI 14  %.1f   MACD / Signal  %.5g / %.5g",rsi,m,signal))
        for output in outputs.prefix(5) {
            guard let key = output.series.keys.sorted().first,let p = output.series[key]?.last(where:{abs($0.time-last.timestamp.timeIntervalSince1970)<0.5}) else { continue }
            lines.append(output.label+" · "+key+" "+String(format:"%.6g",p.value))
        }
        lines.append(test)
        lines.append(t("Scenarios · conditional","سناریوهای احتمالی"))
        lines.append(t("Bullish if closes hold above ","صعودی در صورت تثبیت بالای ")+price(high)+t(". Invalid on a close back below it.",". با بسته شدن زیر این سطح باطل می‌شود."))
        lines.append(t("Bearish if closes hold below ","نزولی در صورت تثبیت زیر ")+price(low)+t(". Invalid on a close back above it.",". با بسته شدن بالای این سطح باطل می‌شود."))
        lines.append(t("Conclusion · ","نتیجه · ")+trend+t(". Positive / negative signals · ",". نشانه‌های مثبت / منفی · ")+"\(summary.buyCount) / \(summary.sellCount)")
        lines.append(t("For learning only. No outcome is guaranteed.","صرفاً آموزشی است. هیچ نتیجه‌ای تضمین نیست."))
        return lines.joined(separator:"\n\n")
    }
}
