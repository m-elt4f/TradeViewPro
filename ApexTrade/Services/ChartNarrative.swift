import Foundation

enum ChartTopic:Equatable,Sendable {
    case trend,levels,support,resistance,momentum,volume,bullish,bearish,invalidation
    static func parse(_ raw:String) -> ChartTopic? {
        let key = ChartRequest.key(raw.replacingOccurrences(of:"ي",with:"ی").replacingOccurrences(of:"ك",with:"ک"))
        switch key {
        case "why","whyisthat","explain","trend","whatisthetrend","whyisbearish","whyisbullish","چرا","دلیلشچیست","روند","روندچگونهاست": return .trend
        case "levels","keylevels","supportandresistance","سطوحمهم","حمایتومقاومت": return .levels
        case "support","whereissupport","whatisthesupport","supportlevel","حمایت","حمایتکجاست","سطححمایتکجاست": return .support
        case "resistance","whereisresistance","whatistheresistance","resistancelevel","مقاومت","مقاومتکجاست","سطحمقاومتکجاست": return .resistance
        case "volume","whataboutvolume","isvolumestrong","حجم","حجمچطوراست","حجممعاملات","حجمچطور": return .volume
        case "momentum","rsi","macd","explainrsi","whatdoesrsimean","شتاب","قدرتحرکت","شاخصها": return .momentum
        case "bullish","bullishscenario","whatifitbreaksresistance","صعودی","سناریویصعودی","اگرمقاومتبشکند": return .bullish
        case "bearish","bearishscenario","whatifitbreakssupport","نزولی","سناریوینزولی","اگرحمایتبشکند": return .bearish
        case "invalidation","whatinvalidatesthis","whatwouldinvalidatethis","ابطال","چهوقتبیاعتبارمیشود": return .invalidation
        default: return nil
        }
    }
}

/// Observations, explanations and conditions are composed from the same closed-bar snapshot.
struct ChartNarrative {
    let english:Bool
    let precision:Int
    func isolate(_ s:String) -> String { english ? s:"\u{2066}"+s+"\u{2069}" }
    func decimal(_ d:Double) -> String {
        let s = String(format:"%.1f",d)
        return english ? s:s.replacingOccurrences(of:".",with:"٫")
    }
    private func price(_ value:Double) -> String {
        let s = String(format:"%.*f",min(10,max(0,precision)),value)
        return isolate(english ? s:s.replacingOccurrences(of:".",with:"٫"))
    }
    private func t(_ en:String,_ fa:String) -> String { english ? en:fa }

    private func flow(_ volume:Double?) -> String {
        guard let v = volume,v.isFinite else {
            return t("There’s no reliable volume comparison for this bar.","برای سنجش حجم این کندل، دادهٔ کافی در دست نیست.")
        }
        if v >= 1.2 {
            return t("Volume was \(decimal(v)) times the 20-bar average. More activity adds weight to this move, but doesn’t establish direction.",
                     "حجم معاملات \(isolate(decimal(v))) برابر میانگین ۲۰ کندل پیشین بود. این نشان می‌دهد که معامله‌گران فعال‌تر بوده‌اند؛ اما حجم به‌تنهایی جهت حرکت را روشن نمی‌کند.")
        }
        if v <= 0.8 {
            let percent = isolate(String(Int((v*100).rounded())))
            return t("Volume reached only \(percent)% of its 20-bar average, so there’s less participation behind this move.",
                     "حجم معاملات تنها به \(percent) درصد میانگین ۲۰ کندل پیشین رسید؛ پس این حرکت با مشارکت کم‌تری همراه بوده است.")
        }
        return t("Volume was close to its 20-bar average, offering little extra evidence.","حجم معاملات نزدیک به میانگین ۲۰ کندل پیشین بود و نشانهٔ تازه‌ای به دست نمی‌دهد.")
    }

    private func evidence(_ rsi:Double,_ spread:Double) -> String {
        let reading = isolate("RSI "+decimal(rsi))
        let macd = isolate("MACD")
        let pressure = rsi > 55 ? t("Gains outweighed losses","در مجموع، افزایش قیمت بیشتر از کاهش آن بوده است") :
            rsi < 45 ? t("Losses outweighed gains","در مجموع، کاهش قیمت بیشتر از افزایش آن بوده است") :
            t("Gains and losses were close","اندازهٔ افزایش و کاهش قیمت نزدیک به هم بوده است")
        let first = t("\(pressure) over 14 bars (\(reading)). ","در ۱۴ کندل اخیر، \(pressure) (\(reading)). ")
        if spread == 0 { return first+t("MACD sits on its signal line, with no clear bias.","خط \(macd) با خط سیگنال برابر است و جهت روشنی نشان نمی‌دهد.") }
        let contrary = (spread > 0 && rsi < 45) || (spread < 0 && rsi > 55)
        let lead = contrary ? t("Yet ","با این حال، "):""
        if spread > 0 {
            return first+lead+t("MACD is above its signal line, suggesting momentum favors buyers.","خط \(macd) بالاتر از خط سیگنال است؛ یعنی شتاب حرکت بیشتر به سود خریداران است.")
        }
        return first+lead+t("MACD is below its signal line, suggesting momentum favors sellers.","خط \(macd) پایین‌تر از خط سیگنال است؛ یعنی شتاب حرکت بیشتر به سود فروشندگان است.")
    }

    func answer(last:Candle,low:Double,high:Double,direction:Int,structure:Int,rsi:Double,
                spread:Double,volume:Double?,topic:ChartTopic?,gap:Bool) -> String {
        let c = price(last.close),l = price(low),h = price(high)
        let above = last.close > high,below = last.close < low
        let trend:String
        if direction > 0 {
            trend = t("Uptrend\nThe candle closed at \(c), above the 20-bar average. That average is above the 50-bar average, which favors buyers.",
                      "روند: بیشتر صعودی به نظر می‌رسد؛ زیرا قیمت در \(c) و بالاتر از میانگین ۲۰ کندل بسته شد. این میانگین نیز بالاتر از میانگین ۵۰ کندل است.")
        } else if direction < 0 {
            trend = t("Downtrend\nThe close at \(c) was below the 20-bar average, which is itself below the 50-bar average. Both comparisons favor sellers.",
                      "روند: بیشتر نزولی به نظر می‌رسد؛ زیرا قیمت در \(c) و زیر میانگین ۲۰ کندل بسته شد. این میانگین هم از میانگین ۵۰ کندل پایین‌تر است.")
        } else {
            trend = t("Mixed trend\nAt \(c), the close and the 20- and 50-bar averages don’t line up in one direction.",
                      "روند: هنوز جهت روشنی ندارد. آخرین قیمت بسته‌شدن، \(c)، و میانگین‌های ۲۰ و ۵۰ کندل هم‌سو نیستند.")
        }
        let shape = structure > 0 ? t("Both ends of the previous 20-bar range rose versus the 20 bars before it.","در مقایسه با دورهٔ ۲۰ کندلی پیش‌تر، هم سقف و هم کف قیمت بالاتر رفته‌اند.") :
            structure < 0 ? t("The prior 20 bars made a lower high and a lower low than the preceding 20.","در دو دورهٔ پیاپی ۲۰ کندلی، هم سقف و هم کف قیمت پایین‌تر آمده‌اند.") :
            t("The last two 20-bar ranges show no consistent shift.","مقایسهٔ دو دورهٔ اخیر ۲۰ کندلی، جابه‌جایی روشنی در یک جهت نشان نمی‌دهد.")
        let support = t("Support: \(l)","حمایت: \(l)")
        let resistance = t("Resistance: \(h)","مقاومت: \(h)")
        let event:String
        if above { event = t("The close cleared the previous 20-bar high. The next test is whether it holds as support.","قیمت بالاتر از سقف ۲۰ کندل پیشین بسته شد. اکنون باید دید آیا همین سطح نقش حمایت را می‌گیرد یا نه.") }
        else if below { event = t("The close broke the previous 20-bar low. That floor may now act as resistance.","قیمت زیر کف ۲۰ کندل پیشین بسته شد. این سطح اکنون می‌تواند به مقاومت تبدیل شود.") }
        else if last.high > high || last.low < low {
            event = t("A wick crossed the boundary and the close came back inside. A reversal is still unconfirmed.","سایهٔ کندل از محدوده گذشت، ولی قیمت در داخل آن بسته شد. ممکن است بازار این سطح را نپذیرفته باشد؛ برگشت روند هنوز تأیید نشده است.")
        } else { event = t("These are the low and high of the previous 20 candles. The close stayed within them.","این دو سطح، کف و سقف ۲۰ کندل پیشین‌اند. قیمت هنوز در همین محدوده بسته شده است.") }
        let levels = t("Support and resistance","حمایت و مقاومت:")+"\n• "+support+"\n• "+resistance+"\n"+event
        let bull = above ? t("Another close above \(h) would support the breakout. A close below it would undo that confirmation.","اگر کندل بعدی هم بالای \(h) بسته شود، شکست مقاومت اعتبار بیشتری می‌گیرد. بسته‌شدن زیر آن، این برداشت را بی‌اعتبار می‌کند.") :
            t("A close above \(h) would favor buyers. Closing back below it would invalidate that break.","اگر قیمت بالای \(h) بسته شود، احتمال ادامهٔ حرکت صعودی بیشتر می‌شود. بسته‌شدن دوباره زیر آن، این سناریو را بی‌اعتبار می‌کند.")
        let bear = below ? t("Another close below \(l) would reinforce the breakdown. A close above it would undo that confirmation.","اگر کندل بعدی هم زیر \(l) بسته شود، شکست حمایت اعتبار بیشتری می‌گیرد. بسته‌شدن بالای آن، این برداشت را بی‌اعتبار می‌کند.") :
            t("A close below \(l) would favor sellers. Closing back above it would invalidate that break.","اگر قیمت زیر \(l) بسته شود، سناریوی نزولی قوت می‌گیرد. بسته‌شدن دوباره بالای آن، این سناریو را بی‌اعتبار می‌کند.")
        let volumeText = flow(volume)
        let push = evidence(rsi,spread)
        let takeaway:String
        if gap { takeaway = t("There are gaps between bars. Treat comparisons with caution.","میان کندل‌ها وقفه دیده می‌شود؛ مقایسه را با احتیاط بخوانید.") }
        else if above || below { takeaway = t("The break is visible on a closed bar. Continuation still needs confirmation.","شکست در کندل بسته‌شده دیده می‌شود؛ ادامهٔ حرکت هنوز به تأیید نیاز دارد.") }
        else if (direction < 0 && spread > 0) || (direction > 0 && spread < 0) {
            takeaway = t("Momentum is pushing against the trend. A short counter-move is possible, but a reversal is unconfirmed.","شتاب حرکت برخلاف روند است. یک برگشت کوتاه ممکن است، اما تغییر روند هنوز تأیید نشده است.")
        } else { takeaway = t("The close hasn’t broken the range. The open candle can still change.","قیمت هنوز بیرون از محدوده بسته نشده است. وضعیت کندل باز می‌تواند تغییر کند.") }

        let parts:[String]
        switch topic {
        case .trend: parts = [trend,shape,push]
        case .levels: parts = [levels]
        case .support: parts = [support+"\n"+t("It was the lowest price in the previous 20 bars.","این پایین‌ترین قیمت در ۲۰ کندل پیشین بود."),bear]
        case .resistance: parts = [resistance+"\n"+t("It was the highest price in the previous 20 bars.","این بالاترین قیمت در ۲۰ کندل پیشین بود."),bull]
        case .volume: parts = [volumeText,event]
        case .momentum: parts = [push,volumeText]
        case .bullish: parts = [bull,event]
        case .bearish: parts = [bear,event]
        case .invalidation: parts = [t("A bullish break fails on a close back below \(h). A bearish break fails on a close back above \(l). A wick alone doesn’t qualify.","اگر پس از شکست مقاومت، قیمت دوباره زیر \(h) بسته شود، سناریوی صعودی اعتبارش را از دست می‌دهد. برای شکست حمایت، بسته‌شدن دوباره بالای \(l) سناریوی نزولی را بی‌اعتبار می‌کند. سایهٔ کندل به‌تنهایی کافی نیست.")]
        case nil:
            parts = [trend+" "+shape,levels,t("Momentum and volume\n","شتاب و حجم:\n")+push+" "+volumeText,
                     t("Scenarios\n","سناریوها:\n")+t("Bullish · ","صعودی: ")+bull+"\n"+t("Bearish · ","نزولی: ")+bear,
                     t("Conclusion\n","نتیجه: ")+takeaway]
        }
        return ((gap && topic != nil ? [takeaway]:[])+parts).joined(separator:"\n\n")
    }
}
