import SwiftUI

struct ChartNews: View {
    let symbol: MarketSymbol
    @State private var open = false
    var body: some View {
        Button { open = true } label: {
            Image(systemName:"bolt.fill").font(.caption.bold()).foregroundStyle(.white)
                .frame(width:24,height:24).background(.purple.gradient,in:Circle()).padding(6).contentShape(Rectangle())
        }.accessibilityLabel("Chart news").accessibilityIdentifier("chart.news")
        .sheet(isPresented:$open) {
            NavigationStack {
                NewsDesk(symbol:symbol,calendar:false,focused:true).id(symbol.id)
                    .navigationTitle(symbol.ticker+" · Headlines").navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Done") { open = false } }
            }.presentationDetents([.medium,.large]).presentationDragIndicator(.visible).presentationBackground(.ultraThinMaterial)
        }
    }
}

struct NewsDesk: View {
    @Environment(AppEnvironment.self) private var env
    let symbol: MarketSymbol
    let calendar: Bool
    var focused = false
    @AppStorage("desk.dari") private var dari = false
    @State private var rows = [Bulletin]()
    @State private var missing = [String]()
    @State private var loading = true
    @State private var filter = 0
    @State private var checked: Date?
    private var current: [Bulletin] {
        if calendar {
            let future = rows.filter { $0.date >= Date() }
            return filter == 2 ? rows.filter { $0.date < Date() }.reversed().map { $0 } :
                future.filter { filter != 1 || $0.importance.lowercased() == "high" }
        }
        if filter == 1 { return rows.filter { $0.matches(symbol) } }
        if filter == 2 { return rows.filter { $0.source == "CryptoSlate" || $0.categoryCrypto } }
        return rows
    }
    var body: some View {
        let visible = current
        List {
            Section {
                Picker("Coverage",selection:$filter) {
                    Text(calendar ? "Upcoming":"All").tag(0)
                    Text(calendar ? "High":symbol.ticker).tag(1)
                    Text(calendar ? "Recent":"Crypto").tag(2)
                }.pickerStyle(.segmented)
                Picker("Language",selection:$dari) {
                    Text("English").tag(false)
                    Text("دری · Dari").tag(true)
                }.pickerStyle(.segmented)
                if dari { Text("Tap to send the public text to MyMemory for machine translation. Anonymous limit 5,000 characters/day.").font(.caption) }
                if calendar {
                    Text("Device local time · \(TimeZone.current.identifier). Importance is a Trade World classification. Scheduled figures appear only if supplied.").font(.caption)
                }
                if loading { ProgressView("Checking sources…") }
                if let checked { Text("Checked \(checked.formatted())").font(.caption2).foregroundStyle(.secondary) }
                if !missing.isEmpty {
                    Text("Unavailable or cached · "+missing.joined(separator:", ")).font(.caption).foregroundStyle(.orange)
                }
            }
            if visible.isEmpty && !loading {
                Text(missing.isEmpty ? "No direct mentions. Try another filter." : "No matching items available. Pull to retry.").foregroundStyle(.secondary)
                if !calendar && filter == 1 {
                    Section(symbol.isCrypto ? "Broader crypto headlines":"Broader market headlines") {
                        ForEach(rows.filter { ($0.source == "CryptoSlate") == symbol.isCrypto }.prefix(8)) { row in
                            DeskRow(row:row,dari:dari,relevant:nil)
                        }
                    }
                }
            }
            ForEach(visible) { row in
                DeskRow(row:row,dari:dari,relevant:!calendar && row.matches(symbol) ? symbol.ticker:nil)
            }
        }
        .scrollContentBackground(.hidden)
        .onAppear { if focused { filter = 1 } }
        .refreshable { await refresh() }
        .task(id:calendar) {
            while !Task.isCancelled {
                await refresh()
                do { try await Task.sleep(for:.seconds(900)) } catch { return }
            }
        }
    }
    private func refresh() async {
        loading = true
        if APIConfiguration.apiKey(for:.finnhub) != nil { await env.refreshNewsAndCalendar() }
        var items = [Bulletin](), failed = [String]()
        let sources = DeskSource.allCases.filter { $0.calendar == calendar }
        await withTaskGroup(of:(DeskSource,[Bulletin],Bool).self) { group in
            for source in sources {
                group.addTask {
                    let (part,ok) = await DeskService.shared.load(source)
                    return (source,part,ok)
                }
            }
            for await (source,part,ok) in group {
                items += part
                if !ok { failed.append(source.rawValue) }
            }
        }
        if calendar {
            for e in env.economicEvents {
                var fields = [String]()
                if let p = e.previous { fields.append("Previous "+p) }
                if let f = e.estimate { fields.append("Forecast "+f) }
                if let a = e.actual { fields.append("Actual "+a) }
                items.append(Bulletin(title:e.country+" · "+e.event,detail:fields.joined(separator:" · "),source:"Finnhub",date:e.time,link:URL(string:"https://finnhub.io/calendar/economic")!,importance:e.impact))
            }
        } else {
            for article in env.newsArticles {
                guard let url = URL(string:article.url),url.scheme == "https" else { continue }
                items.append(Bulletin(title:article.headline,detail:String(article.summary.prefix(240)),source:article.source,date:article.publishedAt,link:url))
            }
        }
        guard !Task.isCancelled else { return }
        var seen = Set<String>()
        rows = items.filter { $0.date.timeIntervalSinceNow > -31*86400 && (calendar || $0.date <= Date()) && seen.insert($0.id).inserted }
            .sorted { calendar ? $0.date < $1.date : $0.date > $1.date }
        missing = failed.sorted(); loading = false; checked = Date()
    }
}

private extension Bulletin {
    var categoryCrypto: Bool { ["bitcoin","crypto","ethereum"].contains(where:title.lowercased().contains) }
}

private struct DeskRow: View {
    let row: Bulletin
    let dari: Bool
    let relevant: String?
    @State private var result: String?
    @State private var busy = false
    @State private var failed = false
    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text(row.source).bold()
                if let relevant { Text(relevant).foregroundStyle(.purple) }
                Spacer()
                if !row.importance.isEmpty { Text(row.importance).foregroundStyle(.orange) }
            }.font(.caption)
            Text(row.date.formatted(date:.abbreviated,time:.shortened)).foregroundStyle(.secondary).font(.caption.monospacedDigit())
            Link(destination:row.link) {
                Label(row.title,systemImage:"arrow.up.right.square").font(.headline)
            }.buttonStyle(.plain)
            if !row.detail.isEmpty && row.detail != row.title {
                Text(row.importance.isEmpty ? "Key points · extractive summary":"Reported figures").font(.caption.bold())
                Text(row.detail).font(.subheadline).foregroundStyle(.secondary)
            }
            if dari {
                if let result {
                    Text("ترجمهٔ ماشینی · دری\n"+result).font(.body).lineSpacing(5)
                        .frame(maxWidth:.infinity,alignment:.leading).environment(\.layoutDirection,.rightToLeft)
                } else {
                    Button(busy ? "…" : "Translate · ترجمه به دری") {
                        busy = true
                        Task {
                            do { result = try await DeskService.shared.translate(row.title+". "+row.detail) }
                            catch { failed = true }
                            busy = false
                        }
                    }.buttonStyle(.borderless).disabled(busy)
                    if failed { Text("Dari unavailable or quota reached. English retained.").font(.caption) }
                }
            }
        }.padding(.vertical,5)
    }
}
