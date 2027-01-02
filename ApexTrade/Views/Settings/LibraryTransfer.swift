import SwiftUI
import UniformTypeIdentifiers

struct LibraryArchive: Codable, Sendable {
    var version = 1
    var lists: [Watchlist]
    var journal: [JournalEntry]
    var layouts: [SavedChartLayout]
    var templates: [IndicatorTemplate]
    var drawings: [DrawingObject]
    var rules: [PriceAlertRule]
    var strategies: String
    var filters: String

    func validate() throws {
        let studies = templates.flatMap(\.indicators) + layouts.flatMap(\.panes).flatMap(\.indicators)
        guard version == 1,
              lists.allSatisfy({ Set($0.symbolIDs).count == $0.symbolIDs.count }),
              studies.allSatisfy({ config in
                  (0.1...12).contains(config.lineWidth) && config.parameters.values.allSatisfy { (0.001...1000).contains($0) }
              }),
              drawings.allSatisfy({ item in
                  (0.1...12).contains(item.lineWidth) && (0...1).contains(item.opacity) &&
                  item.anchors.count >= item.type.requiredAnchorCount &&
                  item.anchors.allSatisfy { abs($0.price) < 1e15 && abs($0.time) < 1e11 }
              }) else { throw CocoaError(.fileReadCorruptFile) }
    }

    @MainActor func apply(to model: AppEnvironment) {
        func merge<T:Identifiable>(_ incoming: [T], into items: inout [T]) {
            var seen = Set(items.map(\.id))
            for value in incoming where seen.insert(value.id).inserted { items.append(value) }
        }
        let migrated = lists.map { list in
            var copy = list
            copy.symbolIDs = SymbolCatalog.migrated(list.symbolIDs)
            return copy
        }
        merge(migrated,into:&model.watchlists)
        merge(journal,into:&model.journalEntries)
        merge(layouts,into:&model.savedLayouts)
        merge(templates,into:&model.indicatorTemplates)
        let anchors = drawings.map { drawing in
            var copy = drawing
            copy.symbolID = SymbolCatalog.symbol(forID:drawing.symbolID)?.id ?? drawing.symbolID
            return copy
        }
        merge(anchors,into:&model.drawings)
        let disabled = rules.map { rule in var copy = rule; copy.isEnabled = false; return copy }
        merge(disabled,into:&model.alertRules)
        for (key,text) in [("strategy.library",strategies),("scans",filters)] {
            let all = (UserDefaults.standard.string(forKey:key) ?? "") + "\n" + text
            let unique = Set(all.components(separatedBy:"\n").filter { !$0.isEmpty })
            UserDefaults.standard.set(unique.sorted().joined(separator:"\n")+"\n",forKey:key)
        }
        model.persistWatchlists(); model.persistJournal(); model.persistLayouts()
        model.persistTemplates(); model.persistDrawings(); model.persistAlerts()
    }
}

struct LibraryTransfer: View {
    @Environment(AppEnvironment.self) private var model
    @State private var url: URL?
    @State private var importing = false
    @State private var message = ""
    @State private var pending: LibraryArchive?
    @AppStorage("strategy.library") var strategies = ""
    @AppStorage("scans") var filters = ""

    var body: some View {
        Section("Private library") {
            Text("Includes lists, journal, layouts, drawings, templates, strategies, scans and alert rules. Excludes credentials, history, open trades and cached quotes. Shared JSON is readable by recipients.").font(Desk.caption)
            Button("Prepare library JSON") {
                let archive = LibraryArchive(lists:model.watchlists,journal:model.journalEntries,layouts:model.savedLayouts,
                    templates:model.indicatorTemplates,drawings:model.drawings,rules:model.alertRules,strategies:strategies,filters:filters)
                do {
                    let target = FileManager.default.temporaryDirectory.appendingPathComponent("TradeWorld-library.json")
                    try JSONEncoder().encode(archive).write(to:target,options:[.atomic,.completeFileProtection])
                    url = target; message = ""
                } catch { message = error.localizedDescription }
            }
            if let url { ShareLink(item:url) }
            Button("Import library…") { importing = true }
            if !message.isEmpty { Text(message).font(Desk.caption) }
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.json]) { result in
            do {
                let path = try result.get()
                let scoped = path.startAccessingSecurityScopedResource()
                defer { if scoped { path.stopAccessingSecurityScopedResource() } }
                guard (try path.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0) < 32*1024*1024 else { throw CocoaError(.fileReadTooLarge) }
                let archive = try JSONDecoder().decode(LibraryArchive.self,from:Data(contentsOf:path))
                try archive.validate()
                pending = archive
            } catch { message = error.localizedDescription }
        }
        .confirmationDialog("Merge new items? Existing IDs are preserved and imported alerts start disabled.",
                            isPresented:Binding(get:{pending != nil},set:{ if !$0 { pending = nil } }),titleVisibility:.visible) {
            Button("Merge library") {
                pending?.apply(to:model)
                message = "Library merged."
                pending = nil
            }
        }
    }
}
