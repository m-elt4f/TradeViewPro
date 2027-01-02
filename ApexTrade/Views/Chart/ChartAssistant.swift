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

    private var mark: some View {
        ZStack {
            Circle().fill(Color(red:0.01,green:0.15,blue:0.23).opacity(0.9))
            if #available(iOS 26.0, *) {
                Color.clear.glassEffect(.regular.tint(.cyan.opacity(0.13)).interactive(),in:Circle())
            }
            Circle().strokeBorder(.linearGradient(colors:[.white.opacity(0.8),.cyan.opacity(0.35)],startPoint:.topLeading,endPoint:.bottomTrailing))
            RoundedRectangle(cornerRadius:10).fill(.white.gradient).frame(width:29,height:24)
                .overlay {
                    Capsule().fill(Color(red:0.03,green:0.17,blue:0.23)).frame(width:23,height:13)
                    HStack(spacing:6) {
                        ForEach(0..<2,id:\.self) { _ in Capsule().fill(.cyan).frame(width:4,height:7) }
                    }
                }
                .overlay(alignment:.top) { Capsule().fill(.white).frame(width:7,height:3).offset(y:-4) }
        }.frame(width:44,height:44).contentShape(Circle())
    }

    var body: some View {
        GeometryReader { geo in
            let place = AssistantPlacement(size:geo.size)
            let base = place.point(x < 0 ? (oldRight ? 0.79:0):x,y)
            let d = translation ?? .zero
            let p = place.clamp(CGPoint(x:base.x+d.width,y:base.y+d.height))
            mark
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
            ResearchPanel(replay:replay).presentationDetents([.large]).presentationDragIndicator(.visible)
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
        return ChartRequest.command(raw,selected:symbol,tf:tf)
    }
}

private struct MessageBubble: View {
    let item: ChartMessage
    var body: some View {
        VStack(alignment:item.rtl ? .trailing:.leading,spacing:8) {
            if let picture = item.thumbnail {
                Image(decorative:picture,scale:1).resizable().scaledToFit()
                    .frame(maxWidth:170,maxHeight:150).clipShape(RoundedRectangle(cornerRadius:12))
            }
            Text(item.text).font(.callout).lineSpacing(4).textSelection(.enabled)
                .environment(\.layoutDirection,item.rtl ? .rightToLeft:.leftToRight)
                .accessibilityIdentifier(item.user ? "research.user":"research.result")
        }
        .padding(14)
        .background(item.user ? Color.cyan.opacity(0.18):Color.primary.opacity(0.065),in:RoundedRectangle(cornerRadius:19))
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
        let bars = env.candles,outputs = env.indicatorOutputs
        let loading = env.isLoadingChart, freshness = env.dataFreshness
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
                    let history = try await MarketDataManager.shared.fetchCandles(symbol:req.symbol,timeframe:req.interval)
                    data = history.candles; actual = history.symbol; source = history.freshness
                }
                try Task.checkCancellation()
                let active = current && replay == nil && actual.id == selected.id ? outputs:[]
                let analysis = Task.detached(priority:.userInitiated) {
                    ChartResearch.report(symbol:actual,tf:req.interval,rows:data,outputs:active,english:language)
                }
                let report = await withTaskCancellationHandler { await analysis.value } onCancel: { analysis.cancel() }
                try Task.checkCancellation()
                let introduction = t("Baymax · Let’s check the evidence first.\n","بیمکس · نخست شواهد چارت را ببینیم.\n")
                let badge = current && replay != nil ? "REPLAY":source.badgeText
                reply("\(introduction)\(prefix)\(badge) · \(report)")
            } catch {
                if !Task.isCancelled { reply(t("Image or market data unavailable. Check the source and retry.","تصویر یا دادهٔ بازار در دسترس نیست. دوباره تلاش کنید.")) }
            }
        }
    }
    private var composer: some View {
        VStack(spacing:8) {
            HStack {
                Button { analyze(t("Analyze this chart","این چارت را تحلیل کن")) } label: {
                    Label(t("Analyze Current Chart","تحلیل چارت فعلی"),systemImage:"chart.xyaxis.line")
                        .font(.subheadline.weight(.semibold))
                }.accessibilityIdentifier("research.current").disabled(work != nil)
                Spacer()
                if work != nil { ProgressView().controlSize(.small) }
            }.padding(.horizontal,10)
            HStack(alignment:.center,spacing:4) {
                PhotosPicker(selection:$photo,matching:.images) {
                    Image(systemName:"photo").frame(width:40,height:44)
                }.disabled(work != nil).accessibilityLabel(t("Import chart","افزودن عکس چارت"))
                    .accessibilityIdentifier("research.photo")
                TextField(t("Analyze Bitcoin","بیت کوین را تحلیل کن"),text:$prompt,axis:.vertical)
                    .lineLimit(1...4).focused($focused).submitLabel(.send)
                    .environment(\.layoutDirection,english ? .leftToRight:.rightToLeft)
                    .accessibilityIdentifier("research.prompt")
                if work != nil {
                    Button { stop() } label: { Image(systemName:"stop.circle.fill").font(.title).frame(width:44,height:44) }
                        .accessibilityLabel(t("Cancel","لغو"))
                } else {
                    Button { analyze(prompt) } label: { Image(systemName:"arrow.up.circle.fill").font(.title).frame(width:44,height:44) }
                        .disabled(prompt.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                        .accessibilityLabel(t("Send","ارسال")).accessibilityIdentifier("research.send")
                }
            }.padding(.horizontal,5).padding(.vertical,3).liquidGlassCard(cornerRadius:25)
        }.padding(.horizontal,12).padding(.vertical,8)
    }
    var body: some View {
        NavigationStack {
            VStack(spacing:0) {
                HStack {
                    Text(env.selectedSymbol.ticker+" · "+env.selectedSymbol.exchange+" · "+env.timeframe.rawValue)
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    Picker("Language",selection:$english) {
                        Text("دری").tag(false); Text("English").tag(true)
                    }.pickerStyle(.segmented).frame(width:142).disabled(work != nil)
                }.padding(.horizontal).padding(.bottom,8)
                Divider()
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing:12) {
                            Text(t("Baymax · Let’s review the chart one step at a time. Photos stay private. Use an interval like 15m to follow up.","بیمکس · چارت را گام‌به‌گام بررسی کنیم · عکس‌ها خصوصی می‌مانند. برای ادامه بازه‌ای مثل 15m بفرستید."))
                                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                            ForEach(thread.messages) { item in MessageBubble(item:item).id(item.id) }
                        }.padding(14)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of:thread.messages.last?.id,initial:true) {
                        let messages = thread.messages
                        let first = messages.last?.user == false ? messages.dropLast().last:messages.last
                        if let id = first?.id { proxy.scrollTo(id,anchor:.top) }
                    }
                }
                composer
            }
            .navigationTitle("Trade World AI").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button("Close",systemImage:"xmark") { dismiss() }.accessibilityIdentifier("research.close")
                }
                ToolbarItem(placement:.primaryAction) {
                    Button("Clear conversation",systemImage:"trash") {
                        thread.messages = []; thread.previous = nil
                    }.disabled(work != nil || thread.messages.isEmpty)
                }
            }
            .onChange(of:photo) { if let photo { analyze("",image:photo); self.photo = nil } }
            .onDisappear { stop() }
        }
    }
}
