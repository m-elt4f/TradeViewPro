import SwiftUI
import PhotosUI

struct AssistantPlacement {
    let size: CGSize
    var right: CGFloat { max(25,size.width-96) }
    var top: CGFloat { min(68,size.height/2) }
    var span: CGFloat { max(0,size.height-top-78) }
    func clamp(_ point: CGPoint) -> CGPoint {
        CGPoint(x:max(25,min(right,point.x)),y:max(top,min(top+span,point.y)))
    }
    func dock(_ p: CGPoint) -> (Bool,Double) {
        (p.x > (right+25)/2,Double((clamp(p).y-top)/max(1,span)))
    }
}

struct ChartAssistant: View {
    let replay: Int?
    @AppStorage("assistant.right") private var right = true
    @AppStorage("assistant.level") private var level = 0.62
    @State private var panel = false
    @State private var dim = false
    @State private var touched = false
    @State private var generation = 0
    @State private var delta = CGSize.zero
    @Environment(\.accessibilityReduceMotion) private var reduced
    private func reset() { generation += 1; dim = false }
    private func open() { reset(); panel = true }
    var body: some View {
        GeometryReader { geo in
            let place = AssistantPlacement(size:geo.size)
            let base = CGPoint(x:right ? place.right:25,y:place.top+CGFloat(level)*place.span)
            let p = place.clamp(CGPoint(x:base.x+delta.width,y:base.y+delta.height))
            ZStack {
                if #available(iOS 26.0, *) {
                    Color.clear.glassEffect(.regular.interactive(),in:Circle())
                } else { Circle().fill(.thinMaterial) }
                Circle().strokeBorder(.linearGradient(colors:[.mint,.white.opacity(0.45),.red],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1)
                Image("BrandEarth").resizable().scaledToFit().scaleEffect(1.76).frame(width:37,height:37).clipShape(Circle())
                Text("AI").font(.caption2.bold()).foregroundStyle(.white).padding(.horizontal,4).background(.black.opacity(0.82),in:Capsule()).offset(y:14)
            }.frame(width:46,height:46).contentShape(Circle())
            .opacity(dim && !panel && !touched ? 0.3:1)
            .accessibilityElement(children:.ignore).accessibilityLabel("Trade World AI")
            .accessibilityIdentifier("chart.assistant").accessibilityAddTraits(.isButton)
            .accessibilityValue(dim ? "Idle":"Active")
            .accessibilityAction { open() }
            .accessibilityAction(named:"Switch side") { right.toggle(); reset() }
            .gesture(DragGesture(minimumDistance:0,coordinateSpace:.global)
                .onChanged { value in
                    if !touched { touched = true; reset() }
                    delta = value.translation
                }
                .onEnded { value in
                    touched = false; reset()
                    let d = value.translation
                    if hypot(d.width,d.height)<7 { delta = .zero; open(); return }
                    let dock = place.dock(CGPoint(x:base.x+d.width,y:base.y+d.height))
                    withAnimation(reduced ? nil:.spring(duration:0.38,bounce:0.18)) {
                        delta = .zero; right = dock.0; level = dock.1
                    }
                })
            .position(p)
        }
        .onAppear { reset() }
        .task(id:generation) {
            guard !panel,!touched else { return }
            do { try await Task.sleep(for:.seconds(5)) } catch { return }
            if !panel && !touched { withAnimation(reduced ? nil:.easeOut(duration:0.4)) { dim = true } }
        }
        .sheet(isPresented:$panel,onDismiss:{ reset() }) {
            ResearchPanel(replay:replay).presentationDetents([.medium,.large]).presentationDragIndicator(.visible).presentationBackground(.ultraThinMaterial)
        }
    }
}

private struct ResearchPanel: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    let replay: Int?
    @AppStorage("research.english") private var english = false
    @State private var prompt = ""
    @State private var photo: PhotosPickerItem?
    @State private var result = ""
    @State private var work: Task<Void,Never>?
    @FocusState private var focused: Bool
    private func t(_ en: String,_ fa: String) -> String { english ? en:fa }
    private func stop() { work?.cancel(); work = nil }
    private func analyze(_ text: String, image: PhotosPickerItem? = nil) {
        stop(); focused = false; result = ""
        let selected = env.selectedSymbol,tf = env.timeframe,language = english
        let bars = env.candles,outputs = env.indicatorOutputs
        let loading = env.isLoadingChart, freshness = env.dataFreshness
        work = Task {
            defer { if !Task.isCancelled { work = nil } }
            do {
                var prefix = ""
                var request = ChartRequest.command(text,selected:selected,tf:tf)
                if let image {
                    guard let bytes = try await image.loadTransferable(type:Data.self) else { throw CocoaError(.fileReadUnknown) }
                    let scan = try await ChartScan.read(bytes)
                    try Task.checkCancellation()
                    prefix = t("Image labels only · not current quotes","فقط برچسب‌های تصویر · نرخ زنده نیست")+"\n"
                    prefix += [scan.symbol?.ticker,scan.period?.rawValue].compactMap{$0}.joined(separator:" ")+"\n"
                    if !scan.labels.isEmpty { prefix += t("Possible axis labels · ","برچسب‌های احتمالی محور · ")+scan.labels.joined(separator:" · ")+"\n" }
                    guard let s = scan.symbol,let interval = scan.period else {
                        result = prefix+t("Cannot reliably match both pair and interval. Enter them, for example BTC-USD 1h.","نماد و بازه با اطمینان خوانده نشد. مثال BTC-USD 1h")
                        return
                    }
                    request = ChartRequest(symbol:s,interval:interval)
                    prefix += t("Separate exchange data follows.","داده‌های جداگانهٔ صرافی در ادامه آمده است.")+"\n\n"
                }
                guard let req = request,req.symbol.supports(req.interval) else {
                    result = t("Chart commands only · Analyze Bitcoin or BTC-USD 1h","فقط تحلیل چارت · بیت کوین را تحلیل کن")
                    return
                }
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
                result = prefix+(current && replay != nil ? "REPLAY":source.badgeText)+" · "+report
            } catch {
                if !Task.isCancelled { result = t("Image or market data unavailable. Check the source and retry.","تصویر یا دادهٔ بازار در دسترس نیست. دوباره تلاش کنید.") }
            }
        }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    Picker("Language",selection:$english) {
                        Text("دری").tag(false); Text("English").tag(true)
                    }.pickerStyle(.segmented)
                    Text(env.selectedSymbol.ticker+" · "+env.selectedSymbol.exchange+" · "+env.timeframe.rawValue).font(.caption.bold())
                    HStack {
                        TextField(t("Analyze Bitcoin","بیت کوین را تحلیل کن"),text:$prompt)
                            .focused($focused).submitLabel(.go).onSubmit { analyze(prompt) }
                        Button { analyze(prompt) } label: { Image(systemName:"arrow.up.circle.fill").font(.title) }.accessibilityLabel("Analyze command")
                    }.padding(12).liquidGlassCard(cornerRadius:18)
                    Button { analyze("Analyze this chart") } label: {
                        Label(t("Analyze Current Chart","تحلیل چارت فعلی"),systemImage:"chart.xyaxis.line").frame(maxWidth:.infinity,minHeight:44).liquidGlassPill(isActive:true)
                    }.accessibilityIdentifier("research.current")
                    PhotosPicker(selection:$photo,matching:.images) {
                        Label(t("Read chart from Photos","خواندن چارت از عکس"),systemImage:"photo")
                    }
                    if work != nil { HStack { ProgressView(); Button(t("Cancel","لغو")) { stop() } } }
                    if !result.isEmpty { Text(result).lineSpacing(4).textSelection(.enabled).accessibilityIdentifier("research.result") }
                    Text(t("On-device rules · Source candles only. Images stay on this device.","محاسبه روی دستگاه با کندل‌های منبع. تصویر در دستگاه می‌ماند.")).font(.footnote).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,alignment:.leading).padding().environment(\.layoutDirection,english ? .leftToRight:.rightToLeft)
            }.scrollDismissesKeyboard(.interactively)
            .navigationTitle("Trade World AI").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Close",systemImage:"xmark") { dismiss() } }
            .onChange(of:photo) { if let photo { analyze("",image:photo); self.photo = nil } }
            .onChange(of:english) { stop(); result = "" }
            .onDisappear { stop() }
        }
    }
}
