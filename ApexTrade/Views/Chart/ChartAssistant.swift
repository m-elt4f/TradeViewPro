import SwiftUI
import PhotosUI
import ImageIO

struct AssistantPlacement {
    let size: CGSize
    private var insetX: CGFloat { min(24,size.width/2) }
    private var insetY: CGFloat { min(24,size.height/2) }
    func clamp(_ point: CGPoint) -> CGPoint {
        CGPoint(x:min(max(insetX,point.x),size.width-insetX),
                y:min(max(insetY,point.y),size.height-insetY))
    }
    func fraction(_ point: CGPoint) -> CGPoint {
        let p = clamp(point)
        return CGPoint(x:(p.x-insetX)/max(1,size.width-2*insetX),
                       y:(p.y-insetY)/max(1,size.height-2*insetY))
    }
    func point(_ x: Double,_ y: Double) -> CGPoint {
        clamp(CGPoint(x:insetX+CGFloat(x)*(size.width-2*insetX),
                      y:insetY+CGFloat(y)*(size.height-2*insetY)))
    }
}

struct RobotFace: View {
    var sleeping = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @State private var blink = false
    var body: some View {
        RoundedRectangle(cornerRadius:12,style:.continuous)
            .fill(.linearGradient(colors:[.white,Color(hex:"#DCE8F2")],startPoint:.top,endPoint:.bottom))
            .frame(width:35,height:28)
            .overlay {
                Capsule().fill(Color(hex:"#082433")).frame(width:28,height:16)
                HStack(spacing:7) {
                    ForEach(0..<2,id:\.self) { _ in
                        Capsule().fill(Color(hex:"#72F4FF"))
                            .frame(width:sleeping ? 6:4,height:sleeping || blink ? 2:8)
                    }
                }
            }
            .overlay(alignment:.top) { Capsule().fill(.white).frame(width:8,height:3).offset(y:-4) }
            .shadow(color:.black.opacity(0.45),radius:2,y:1)
            .frame(width:48,height:48).contentShape(Rectangle())
            .task(id:sleeping || reduced || phase != .active) {
                blink = false
                guard !sleeping,!reduced,phase == .active else { return }
                do {
                    while !Task.isCancelled {
                        try await Task.sleep(for:.milliseconds(Int.random(in:2550...4350)))
                        withAnimation(.easeIn(duration:0.07)) { blink = true }
                        try await Task.sleep(for:.milliseconds(120))
                        withAnimation(.easeOut(duration:0.11)) { blink = false }
                    }
                } catch { blink = false }
            }
    }
}

struct ChartAssistant: View {
    let replay: Int?
    @AppStorage("assistant.right") private var oldRight = true
    @AppStorage("assistant.x") private var x = -1.0
    @AppStorage("assistant.level") private var y = 0.62
    @State private var panel = false
    @State private var dim = false
    @State private var generation = 0
    @GestureState private var translation: CGSize? = nil
    @Environment(\.accessibilityReduceMotion) private var reduced
    private func reset() { generation += 1; dim = false }
    private func open() { reset(); panel = true }

    var body: some View {
        GeometryReader { geo in
            let place = AssistantPlacement(size:geo.size)
            let base = place.point(x < 0 ? (oldRight ? 0.79:0):x,y)
            let d = translation ?? .zero
            let p = place.clamp(CGPoint(x:base.x+d.width,y:base.y+d.height))
            RobotFace(sleeping:dim && !panel && translation == nil)
                .opacity(dim && !panel && translation == nil ? 0.3:1)
                .accessibilityElement(children:.ignore).accessibilityLabel("Trade World AI")
                .accessibilityIdentifier("chart.assistant").accessibilityAddTraits(.isButton)
                .accessibilityValue(dim ? "Idle":"Active")
                .accessibilityAction { open() }
                .accessibilityAction(named:"Switch side") { x = base.x > geo.size.width/2 ? 0:0.8; reset() }
                .accessibilityAdjustableAction { direction in
                    y = min(1,max(0,y + (direction == .increment ? -0.1:0.1))); reset()
                }
                .gesture(DragGesture(minimumDistance:0,coordinateSpace:.global)
                    .updating($translation) { value,state,_ in state = value.translation }
                    .onEnded { value in
                        let delta = value.translation
                        if hypot(delta.width,delta.height)<6 { open(); return }
                        let fraction = place.fraction(CGPoint(x:base.x+delta.width,y:base.y+delta.height))
                        x = Double(fraction.x); y = Double(fraction.y)
                        reset()
                    })
                .position(p)
        }
        .onChange(of:translation != nil) { reset() }
        .onAppear { reset() }
        .task(id:generation) {
            guard !panel,translation == nil else { return }
            do { try await Task.sleep(for:.seconds(5)) } catch { return }
            if !panel && translation == nil { withAnimation(reduced ? nil:.easeOut(duration:0.4)) { dim = true } }
        }
        .sheet(isPresented:$panel,onDismiss:{ reset() }) {
            ResearchPanel(replay:replay).presentationDetents([.large]).presentationDragIndicator(.hidden).presentationBackground(.black).preferredColorScheme(.dark)
        }
    }
}

struct ChartMessage: Identifiable {
    let id = UUID()
    let user: Bool
    let text: String
    let rtl: Bool
    var thumbnail: CGImage?
    static func preview(_ bytes: Data) async -> CGImage? {
        guard let source = CGImageSourceCreateWithData(bytes as CFData,nil),CGImageSourceGetCount(source)>0 else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source,0,[
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,
            kCGImageSourceShouldCacheImmediately:true,
            kCGImageSourceThumbnailMaxPixelSize:360] as CFDictionary)
    }
}

@Observable final class ChartThread {
    var messages = [ChartMessage]()
    var previous: ChartRequest?
    func append(_ item: ChartMessage) {
        messages.append(item)
        if messages.count > 40 { messages.removeFirst(2) }
    }
    func request(_ text: String,symbol: MarketSymbol,tf:Timeframe) -> ChartRequest? {
        let raw = text.trimmingCharacters(in:.whitespacesAndNewlines)
        if let prior = previous {
            if let interval = Timeframe(rawValue:raw) { return ChartRequest(symbol:prior.symbol,interval:interval) }
            if ["again","refresh","update","دوباره","تازهکن"].contains(ChartRequest.key(raw)) { return prior }
        }
        if ChartTopic.parse(raw) != nil { return previous ?? ChartRequest(symbol:symbol,interval:tf) }
        return ChartRequest.command(raw,selected:symbol,tf:tf)
    }
}

struct MessageBubble: View {
    let item: ChartMessage
    private var styled:AttributedString {
        var content = AttributedString(item.text)
        guard !item.user else { return content }
        for heading in ["Uptrend","Downtrend","Mixed trend","Support and resistance","Momentum and volume","Scenarios","Conclusion","روند:","حمایت و مقاومت:","شتاب و حجم:","سناریوها:","نتیجه:"] {
            if let range = content.range(of:heading) {
                content[range].inlinePresentationIntent = .stronglyEmphasized
                content[range].foregroundColor = LiquidGlassTheme.accent
            }
        }
        return content
    }
    var body: some View {
        VStack(alignment:item.rtl ? .trailing:.leading,spacing:8) {
            if let picture = item.thumbnail {
                Image(decorative:picture,scale:1).resizable().scaledToFit()
                    .frame(maxWidth:170,maxHeight:150).clipShape(RoundedRectangle(cornerRadius:12))
            }
            Text(styled).font(item.rtl ? .body:.callout).lineSpacing(item.rtl ? 6:4).textSelection(.enabled)
                .multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                .contextMenu {
                    Button(item.rtl ? "کاپی متن":"Copy message",systemImage:"doc.on.doc") { UIPasteboard.general.string = item.text }
                }
                .environment(\.layoutDirection,item.rtl ? .rightToLeft:.leftToRight)
                .accessibilityIdentifier(item.user ? "research.user":"research.result")
        }
        .padding(.vertical,13).padding(.horizontal,Desk.inset)
        .background(item.user ? Color(hex:"#104A61"):Color(hex:"#17191D"),in:UnevenRoundedRectangle(topLeadingRadius:21,bottomLeadingRadius:item.user ? 21:6,bottomTrailingRadius:item.user ? 6:21,topTrailingRadius:21))
        .padding(item.user ? .leading:.trailing,26)
        .frame(maxWidth:.infinity,alignment:item.user ? .trailing:.leading)
    }
}

private struct ResearchPanel: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    let replay: Int?
    @AppStorage("research.english") private var english = false
    @State private var prompt = ""
    @State private var photo: PhotosPickerItem?
    private var thread: ChartThread { env.chartThread }
    @State private var work: Task<Void,Never>?
    @FocusState private var focused: Bool
    private func t(_ en: String,_ fa: String) -> String { english ? en:fa }
    private func reply(_ text: String) {
        thread.append(ChartMessage(user:false,text:text,rtl:!english))
    }
    private func stop() {
        guard let work else { return }
        work.cancel(); self.work = nil
        reply(t("Analysis cancelled.","تحلیل لغو شد."))
    }
    private func analyze(_ text: String, image: PhotosPickerItem? = nil) {
        stop(); focused = false; prompt = ""
        let label = image == nil ? text:t("Chart image","عکس چارت")
        let message = ChartMessage(user:true,text:label,rtl:label.unicodeScalars.contains { (0x0600...0x06ff).contains($0.value) })
        thread.append(message)
        let selected = env.selectedSymbol,tf = env.timeframe,language = english
        let bars = Array(env.candles.suffix(301)),outputs = env.indicatorOutputs
        let loading = env.isLoadingChart, freshness = env.dataFreshness
        let feedActive = env.connected.contains(selected.provider) && (env.livePriceTick.map { abs($0.time.timeIntervalSinceNow) <= 60 } ?? false)
        work = Task {
            defer { if !Task.isCancelled { work = nil } }
            do {
                var prefix = ""
                var request = thread.request(text,symbol:selected,tf:tf)
                if let image {
                    guard let bytes = try await image.loadTransferable(type:Data.self) else { throw CocoaError(.fileReadUnknown) }
                    let preview = await ChartMessage.preview(bytes)
                    try Task.checkCancellation()
                    if let index = thread.messages.firstIndex(where:{ $0.id == message.id }) { thread.messages[index].thumbnail = preview }
                    let scan = try await ChartScan.read(bytes)
                    try Task.checkCancellation()
                    prefix = t("Image labels only · not current quotes","فقط برچسب‌های تصویر · نرخ زنده نیست")+"\n"
                    prefix += [scan.symbol?.ticker,scan.period?.rawValue].compactMap{$0}.joined(separator:" ")+"\n"
                    if !scan.labels.isEmpty { prefix += t("Possible axis labels · ","برچسب‌های احتمالی محور · ")+scan.labels.joined(separator:" · ")+"\n" }
                    guard let s = scan.symbol,let interval = scan.period else {
                        reply(prefix+t("Cannot reliably match both pair and interval. Enter them, for example BTC-USD 1h.","نماد و بازه با اطمینان خوانده نشد. مثال BTC-USD 1h"))
                        return
                    }
                    request = ChartRequest(symbol:s,interval:interval)
                    prefix += t("Separate exchange data follows.","داده‌های جداگانهٔ صرافی در ادامه آمده است.")+"\n\n"
                }
                guard let req = request,req.symbol.supports(req.interval) else {
                    reply(t("Chart commands only · Analyze Bitcoin or BTC-USD 1h","فقط تحلیل چارت · بیت کوین را تحلیل کن"))
                    return
                }
                thread.previous = req
                let current = image == nil && req.symbol.id == selected.id && req.interval == tf && !loading
                let data: [Candle], actual: MarketSymbol, source: DataFreshness
                if current && (bars.count >= 56 || replay != nil) {
                    data = Array(bars.prefix(replay ?? bars.count).suffix(301)); actual = selected; source = freshness
                } else {
                    let history = try await MarketDataManager.shared.fetchCandles(symbol:req.symbol,timeframe:req.interval,fallback:false)
                    data = history.candles; actual = history.symbol; source = history.freshness
                }
                try Task.checkCancellation()
                let active = current && replay == nil && actual.id == selected.id ? outputs:[]
                let topic = image == nil ? ChartTopic.parse(text):nil
                let analysis = Task.detached(priority:.userInitiated) {
                    ChartResearch.report(symbol:actual,tf:req.interval,rows:data,outputs:active,english:language,topic:topic)
                }
                let report = await withTaskCancellationHandler { await analysis.value } onCancel: { analysis.cancel() }
                try Task.checkCancellation()
                let live = current && feedActive && source == .realTime
                let badge = current && replay != nil ? "REPLAY":(source == .realTime && !live ? "REST":source.badgeText)
                let label = language ? badge:"\u{2066}"+badge+"\u{2069}"
                reply("\(prefix)\(label) · \(report)")
            } catch {
                if !Task.isCancelled { reply(t("Image or market data unavailable. Check the source and retry.","تصویر یا دادهٔ بازار در دسترس نیست. دوباره تلاش کنید.")) }
            }
        }
    }
    private var composer: some View {
        VStack(spacing:8) {
            if !focused,work == nil,thread.previous != nil {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:6) {
                        ForEach([t("Why?","چرا؟"),t("Levels","سطوح مهم"),t("Volume","حجم"),t("Invalidation","ابطال")],id:\.self) { topic in
                            Button(topic) { analyze(topic) }
                                 .font(Desk.secondary).padding(.horizontal,12).frame(minHeight:34)
                                .background(.white.opacity(0.08),in:Capsule()).frame(minHeight:Desk.target)
                        }
                    }
                }.environment(\.layoutDirection,english ? .leftToRight:.rightToLeft)
            }
            HStack {
                Button { analyze(t("Analyze this chart","این چارت را تحلیل کن")) } label: {
                    Label(t("Analyze Current Chart","تحلیل چارت فعلی"),systemImage:"chart.xyaxis.line")
                        .font(Desk.action)
                }.accessibilityIdentifier("research.current").disabled(work != nil)
                Spacer()
                if work != nil { ProgressView().controlSize(.small).accessibilityLabel(t("Analyzing","در حال تحلیل")) }
            }.padding(.horizontal,10)
            HStack(alignment:.center,spacing:4) {
                PhotosPicker(selection:$photo,matching:.images) {
                    Image(systemName:"plus.circle.fill").font(Desk.title).frame(width:Desk.target,height:Desk.target)
                }.disabled(work != nil).accessibilityLabel(t("Import chart","افزودن عکس چارت"))
                    .accessibilityIdentifier("research.photo")
                TextField(t("Analyze Bitcoin","بیت کوین را تحلیل کن"),text:$prompt,axis:.vertical)
                    .lineLimit(1...4).focused($focused).submitLabel(.send).autocorrectionDisabled()
                    .onSubmit { if work == nil && !prompt.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { analyze(prompt) } }
                    .environment(\.layoutDirection,english ? .leftToRight:.rightToLeft)
                    .accessibilityIdentifier("research.prompt")
                if work != nil {
                    Button { stop() } label: { Image(systemName:"stop.circle.fill").font(Desk.title).frame(width:Desk.target,height:Desk.target) }
                        .accessibilityLabel(t("Cancel","لغو"))
                } else {
                    Button { analyze(prompt) } label: { Image(systemName:"arrow.up.circle.fill").font(Desk.title).frame(width:Desk.target,height:Desk.target) }
                        .disabled(prompt.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                        .accessibilityLabel(t("Send","ارسال")).accessibilityIdentifier("research.send")
                }
            }.padding(.horizontal,6).padding(.vertical,5).floatingSurface(28)
        }.padding(.horizontal,12).padding(.vertical,8)
    }
    var body: some View {
        VStack(spacing:0) {
                HStack(spacing:6) {
                    Button { dismiss() } label: {
                        Image(systemName:"chevron.backward").frame(width:Desk.target,height:Desk.target)
                    }.accessibilityLabel(t("Close","بستن")).accessibilityIdentifier("research.close")
                    RobotFace().accessibilityHidden(true)
                    VStack(alignment:.leading,spacing:2) {
                        Text("Baymax").font(Desk.heading)
                        Text(env.selectedSymbol.ticker+" · "+env.selectedSymbol.exchange+" · "+env.timeframe.rawValue)
                             .font(Desk.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    }
                    Spacer(minLength:0)
                    Button { english.toggle() } label: {
                        Text(english ? "دری":"EN").font(Desk.action).frame(minWidth:Desk.target,minHeight:Desk.target).contentShape(Rectangle())
                    }
                        .disabled(work != nil).accessibilityIdentifier("research.language")
                    Button { thread.messages = []; thread.previous = nil } label: {
                        Image(systemName:"trash").frame(width:Desk.target,height:Desk.target)
                    }.accessibilityLabel(t("Clear conversation","پاک کردن گفتگو"))
                        .disabled(work != nil || thread.messages.isEmpty)
                }.padding(6).floatingSurface(28).padding(10)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing:16) {
                            if thread.messages.isEmpty {
                                VStack(spacing:10) {
                                    Image(systemName:"chart.xyaxis.line").font(Desk.title).foregroundStyle(LiquidGlassTheme.accent)
                                    Text("Trade World AI").font(Desk.heading)
                                    Text(t("Start with your chart or a private screenshot. Send an interval like 15m to follow up.","چارت فعلی یا عکس خصوصی آن را تحلیل کنید. برای ادامه بازه‌ای مثل 15m بفرستید."))
                                         .font(Desk.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
                                        .environment(\.layoutDirection,english ? .leftToRight:.rightToLeft)
                                }.padding(24)
                            }
                            ForEach(thread.messages) { item in MessageBubble(item:item).id(item.id) }
                        }.padding(14)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of:focused) { if focused,let last = thread.messages.last { proxy.scrollTo(last.id,anchor:.bottom) } }
                    .onChange(of:thread.messages.last?.id,initial:true) {
                        let messages = thread.messages
                        let first = messages.last?.user == false ? messages.dropLast().last:messages.last
                        if let id = first?.id { proxy.scrollTo(id,anchor:.top) }
                    }
                }
                composer
            }
            .background(Color.black.ignoresSafeArea()).tint(LiquidGlassTheme.accent)
            .onChange(of:photo) { if let photo { analyze("",image:photo); self.photo = nil } }
            .onDisappear { stop() }
    }
}
