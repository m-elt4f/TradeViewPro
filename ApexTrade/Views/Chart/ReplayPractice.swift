import SwiftUI

/// Practice has no reference to AppEnvironment, quote services or an account store.
struct PracticeBook {
    struct Order {
        let long:Bool
        let quantity,stop,target:Double
        var entry = 0.0
        var date:Date?
        var sign:Double { long ? 1:-1 }
        func valid(_ p:Double) -> Bool {
            [quantity,stop,target,p].allSatisfy { $0 > 0 && $0.isFinite } &&
            sign*(p-stop)>0 && sign*(target-p)>0
        }
    }
    struct Fill:Identifiable {
        let id = UUID()
        let order:Order
        let when:Date
        let exit,net,fees:Double
        let reason:String
    }
    private(set) var pending:Order?
    private(set) var position:Order?
    private(set) var history = [Fill]()
    private(set) var balance = 10000.0
    private(set) var closing = false
    private(set) var message = ""
    private(set) var through:Date?
    mutating func queue(_ order:Order,after bar:Candle) {
        guard position == nil,pending == nil,order.valid(bar.close),
              order.quantity*bar.close*1.001 <= balance else {
            message = "Check stop, target, quantity and available cash."
            return
        }
        pending = order
        through = bar.timestamp
        message = "Queued for next open"
    }
    mutating func requestExit() {
        if pending != nil { pending = nil; message = "Cancelled" }
        else if position != nil { closing = true; message = "Exit at next open" }
    }
    mutating func advance(_ c:Candle,final:Bool = false) {
        guard through == nil || c.timestamp > through!,
              [c.low,c.high,c.open,c.close].allSatisfy({ $0.isFinite && $0 > 0 }),
              c.low <= min(c.open,c.close),c.high >= max(c.open,c.close) else { return }
        through = c.timestamp
        if var order = pending {
            pending = nil
            guard order.valid(c.open),order.quantity*c.open*1.001 <= balance else {
                message = "Gap invalidated order or exceeded cash."
                return
            }
            order.entry = c.open; order.date = c.timestamp
            position = order; message = "Filled at open"
        }
        guard let p = position else { return }
        let adverse = p.long ? c.low:c.high
        let favorable = p.long ? c.high:c.low
        let price:Double,reason:String
        if closing { price = c.open; reason = "Manual" }
        else if p.sign*(c.open-p.stop) <= 0 { price = c.open; reason = "Stop gap" }
        else if p.sign*(c.open-p.target) >= 0 { price = p.target; reason = "Target gap" }
        else if p.sign*(adverse-p.stop) <= 0 { price = p.stop; reason = "Stop" }
        else if p.sign*(favorable-p.target) >= 0 { price = p.target; reason = "Target" }
        else if final { price = c.close; reason = "End" }
        else { return }
        let fees = (p.entry+price)*p.quantity*0.001
        let net = (price-p.entry)*p.sign*p.quantity-fees
        balance += net
        history.append(Fill(order:p,when:c.timestamp,exit:price,net:net,fees:fees,reason:reason))
        position = nil; closing = false; message = reason
    }
}

struct PracticeSession:Identifiable {
    let id = UUID()
    let symbol:MarketSymbol
    let tf:Timeframe
    let rows:[Candle]
    let configs:[IndicatorConfig]
    func revealed(_ count:Int) -> [Candle] { Array(rows.prefix(max(0,count))) }
}

struct ReplayPractice:View {
    let session:PracticeSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var count:Int
    @State private var book = PracticeBook()
    @State private var camera = Viewport()
    @State private var speed = 1
    @State private var running = false
    @State private var ticket = false
    @State private var report = false
    @State private var asking = false
    @State private var rendered = 0
    @State private var outputs:[IndicatorOutput] = []
    @State private var reading = ""
    init(session:PracticeSession) {
        self.session = session
        _count = State(initialValue:max(1,session.rows.count/2))
    }
    private var last:Candle { session.rows[count-1] }
    private var finished:Bool { count == session.rows.count }
    private func step() {
        guard !finished else { running = false; return }
        count += 1
        book.advance(last,final:finished)
        if finished { running = false }
    }
    var body:some View {
        NavigationStack {
            VStack(spacing:6) {
                Text(session.symbol.ticker+" · "+session.symbol.exchange+" · "+session.tf.rawValue+" · "+last.timestamp.formatted())
                    .font(.caption.monospacedDigit())
                NativeChart(data:session.revealed(count),outputs:rendered == count ? outputs:[],type:.candlestick,
                            precision:session.symbol.pricePrecision,view:$camera,levels:book.position.map { [$0.stop,$0.entry,$0.target] } ?? [])
                HStack {
                    Button(running ? "Pause":"Play") { running.toggle() }.disabled(finished)
                    Picker("Speed",selection:$speed) { ForEach([1,2,4],id:\.self) { Text("\($0)×").tag($0) } }
                    Button("+1") { running = false; step() }.disabled(finished).accessibilityIdentifier("practice.next")
                    Button("Ledger") { running = false; ticket = true }
                    Button("Analysis") { running = false; report = true }
                }.buttonStyle(.bordered).font(.subheadline).padding(.horizontal,6)
                if book.history.isEmpty && book.position == nil && book.pending == nil {
                    Slider(value:Binding(get:{Double(count)},set:{ running = false; count = Int($0); camera = Viewport() }),
                           in:1...Double(session.rows.count),step:1).padding(.horizontal)
                        .accessibilityLabel("Starting candle")
                }
                Text("\(count) / \(session.rows.count) · "+PriceFormatter.currency(book.balance)+" · "+book.message)
                    .font(.caption.monospacedDigit()).accessibilityIdentifier("practice.progress")
            }.deskSurface().navigationTitle("Replay · DEMO").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button("End") { running = false; dismiss() } }
                    ToolbarItem(placement:.primaryAction) { Button("Reset") { running = false; asking = true } }
                }
                .confirmationDialog("Clear this practice ledger?",isPresented:$asking,titleVisibility:.visible) {
                    Button("Reset practice",role:.destructive) { book = PracticeBook(); camera = Viewport(); count = max(1,session.rows.count/2) }
                }
                .sheet(isPresented:$ticket) { PracticeTicket(book:$book,bar:last,finished:finished) }
                .sheet(isPresented:$report) {
                    NavigationStack {
                        ScrollView { Text(rendered == count ? reading:"Calculating…").padding() }
                            .deskSurface().navigationTitle("Historical only").navigationBarTitleDisplayMode(.inline)
                            .toolbar { Button("Done") { report = false } }
                    }
                }
                .onChange(of:phase) { if phase != .active { running = false } }
                .task(id:running ? speed:0) {
                    while running && !Task.isCancelled {
                        do { try await Task.sleep(for:.milliseconds(1000/speed)) } catch { return }
                        if rendered == count { step() }
                    }
                }
                .task(id:count) { await compute() }
        }
    }
    private func compute() async {
        let snapshot = session,n = count
        let task = Task.detached(priority:.userInitiated) { () -> ([IndicatorOutput],String) in
            let rows = snapshot.revealed(n)
            let studies = snapshot.configs.compactMap { c -> IndicatorOutput? in
                if Task.isCancelled { return nil }
                return TechnicalIndicators.compute(config:c,candles:rows)
            }
            guard !Task.isCancelled,let last = rows.last else { return ([],"") }
            let now = last.timestamp.addingTimeInterval(snapshot.tf == .M1 ? 32*86400:snapshot.tf.seconds)
            return (studies,ChartResearch.report(symbol:snapshot.symbol,tf:snapshot.tf,rows:rows,outputs:studies,english:true,now:now))
        }
        let result = await withTaskCancellationHandler { await task.value } onCancel:{ task.cancel() }
        guard !Task.isCancelled,count == n else { return }
        outputs = result.0; reading = result.1; rendered = n
    }
}

private struct PracticeTicket:View {
    @Binding var book:PracticeBook
    let bar:Candle
    let finished:Bool
    @Environment(\.dismiss) private var dismiss
    @State private var long = true
    @State private var stop = ""
    @State private var target = ""
    @State private var qty = "0.01"
    var body:some View {
        NavigationStack {
            Form {
                Section("Practice · virtual units") {
                    LabeledContent("Balance",value:PriceFormatter.currency(book.balance))
                    LabeledContent("Net realized",value:PriceFormatter.currency(book.balance-10000))
                    LabeledContent("Wins / closed",value:"\(book.history.filter { $0.net > 0 }.count) / \(book.history.count)")
                    LabeledContent("Last close",value:Study.price(bar.close))
                    if !book.message.isEmpty { Text(book.message).foregroundStyle(.secondary) }
                }
                if let order = book.position ?? book.pending {
                    Text((order.long ? "Long ":"Short ")+Study.price(order.quantity)+" · SL "+Study.price(order.stop)+" · TP "+Study.price(order.target))
                    if order.entry > 0 {
                        LabeledContent("Entry",value:Study.price(order.entry))
                        LabeledContent("Open before fees",value:PriceFormatter.currency(order.sign*(bar.close-order.entry)*order.quantity))
                    }
                    Button(book.pending == nil ? "Close next open":"Cancel") { book.requestExit() }.disabled(book.closing)
                } else if !finished {
                    Picker("Side",selection:$long) { Text("Long").tag(true); Text("Short").tag(false) }.pickerStyle(.segmented)
                    TextField("Units",text:$qty).keyboardType(.decimalPad)
                    TextField("Stop price",text:$stop).keyboardType(.decimalPad)
                    TextField("Target price",text:$target).keyboardType(.decimalPad)
                    Button("Queue for next open") {
                        let order = PracticeBook.Order(long:long,quantity:Double(qty) ?? 0,stop:Double(stop) ?? 0,target:Double(target) ?? 0)
                        book.queue(order,after:bar)
                        if book.pending != nil { dismiss() }
                    }
                }
                Text("Historical simulation · 1×, 0.1% per side. Next observed open, adverse stop gaps at open, targets capped. Stop first if both touched. Last bar closes remaining exposure. No depth, funding or FX conversion. Ending discards this ledger.").font(.caption)
                Section("History") {
                    ForEach(book.history.reversed()) { fill in
                        VStack(alignment:.leading) {
                            Text(fill.reason+" · "+PriceFormatter.currency(fill.net)).bold()
                            Text(Study.price(fill.order.entry)+" → "+Study.price(fill.exit)+" · Fees "+Study.price(fill.fees))
                            Text(fill.when.formatted()).font(.caption)
                        }
                    }
                }
            }.deskList().navigationTitle("Practice ledger").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
        }
    }
}
