import Foundation

struct JournalEntry: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var symbolTicker: String
    var side: OrderSide
    var setupTag: String
    var entryPrice: Double
    var exitPrice: Double?
    var quantity: Double
    var thesis: String
    var lessonsLearned: String
    var mood: String = "Disciplined"
    var createdAt: Date = Date()

    var pnl: Double? {
        guard let exitPrice else { return nil }
        let delta = exitPrice - entryPrice
        return (side == .buy ? delta : -delta) * quantity
    }
}

struct MarketNewsArticle: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var headline: String
    var summary: String
    var source: String
    var url: String
    var relatedSymbol: String?
    var publishedAt: Date
    var category: String
}

struct EconomicCalendarEvent: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var event: String
    var country: String
    var impact: String // high, medium, low
    var time: Date
    var actual: String?
    var estimate: String?
    var previous: String?
}
