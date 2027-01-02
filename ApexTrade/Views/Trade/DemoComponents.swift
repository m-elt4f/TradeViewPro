import SwiftUI

struct DemoHeader: View {
    let title:String
    let balance:Double?
    let cash:Double
    let open:Double?
    let realized:Double
    let extra:String
    let detail:String
    let first:String
    let counts:[Int]
    @Binding var page:Int
    let order:()->Void
    private var amount: some View {
        VStack(alignment:.leading,spacing:4) {
            Text(title).font(Desk.badge).tracking(0.5).foregroundStyle(.secondary)
            Text(balance.map { PriceFormatter.currency($0) } ?? "Awaiting quotes")
                .font(.title.bold().monospacedDigit()).minimumScaleFactor(0.72)
        }
    }
    private var newOrder: some View {
        Button(action:order) {
            HStack(spacing:6) { Image(systemName:"plus"); Text("New Order") }.font(Desk.action)
                .padding(.horizontal,Desk.inset).frame(minHeight:46).liquidGlassPill(isActive:true)
        }.buttonStyle(.plain).accessibilityLabel("New Order").accessibilityIdentifier("demo.order")
    }
    private func metric(_ label:String,_ value:String,_ pnl:Double? = nil) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(Desk.caption).foregroundStyle(.secondary)
            Text(value).font(Desk.caption.monospacedDigit().bold())
                .foregroundStyle(pnl.map { $0 >= 0 ? LiquidGlassTheme.bullish:LiquidGlassTheme.bearish } ?? Color.primary)
        }.fixedSize(horizontal:true,vertical:false).frame(maxWidth:.infinity,alignment:.leading)
    }
    private var metrics: some View {
        Group {
            metric("Cash",PriceFormatter.currency(cash))
            metric("Unrealized",open.map { PriceFormatter.currency($0) } ?? "—",open)
            metric("Realized",PriceFormatter.currency(realized),realized)
            metric(extra,detail)
        }
    }
    var body: some View {
        VStack(spacing:14) {
            VStack(alignment:.leading,spacing:16) {
                ViewThatFits(in:.horizontal) {
                    HStack { amount.fixedSize(); Spacer(minLength:6); newOrder.fixedSize(horizontal:true,vertical:false) }
                    VStack(alignment:.leading,spacing:10) { amount; newOrder }
                }
                Divider()
                ViewThatFits(in:.horizontal) {
                    HStack(spacing:12) { metrics }.fixedSize(horizontal:false,vertical:true)
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:140))],alignment:.leading,spacing:12) { metrics }
                }
            }.padding(16).frame(maxWidth:.infinity,alignment:.leading)
                .background(LinearGradient(colors:[LiquidGlassTheme.accent.opacity(0.16),.clear],startPoint:.topTrailing,endPoint:.bottomLeading),in:RoundedRectangle(cornerRadius:24))
                .liquidGlassCard(cornerRadius:24)
            Picker("Activity",selection:$page) {
                Text("\(first) (\(counts[0]))").tag(0)
                Text("Orders (\(counts[1]))").tag(1)
                Text("History (\(counts[2]))").tag(2)
            }.pickerStyle(.segmented)
        }.accessibilityElement(children:.contain).listRowBackground(Color.clear).listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
    }
}

struct DemoEmpty: View {
    let page:Int
    let spot:Bool
    var body: some View {
        VStack(spacing:10) {
            Image(systemName:["chart.bar.xaxis","tray","clock.arrow.circlepath"][page])
                 .font(Desk.title).foregroundStyle(LiquidGlassTheme.actionInk)
            Text([spot ? "No Holdings":"No Open Positions","No Pending Orders","No History"][page]).font(Desk.heading)
            Text([spot ? "Select a USD or USDT pair in Charts and place a demo buy.":"Place a demo order to track margin, stops and P&L.","Resting limit orders will appear here.",spot ? "Completed spot orders will appear here.":"Closed positions will appear here."][page])
                 .font(Desk.secondary).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }.padding(24).frame(maxWidth:.infinity)
    }
}

struct DemoSubmit: View {
    let title:String
    let summary:String
    let submit:()->Void
    @State private var confirm = false
    var body: some View {
        Button { confirm = true } label: {
            Text(title).bold().frame(maxWidth:.infinity,minHeight:44)
        }.buttonStyle(.borderedProminent).tint(Color(hex:"#10627A"))
        .confirmationDialog("Confirm paper order",isPresented:$confirm,titleVisibility:.visible) {
            Button(title,action:submit)
            Button("Cancel",role:.cancel) {}
        } message: { Text(summary) }
    }
}
