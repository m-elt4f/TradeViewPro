import Foundation

/// Finnhub REST provider for Market News, Economic Calendar, and Stock quote backup.
struct FinnhubProvider {
    private let baseURL = "https://finnhub.io/api/v1"

    func fetchMarketNews(category: String = "general") async throws -> [MarketNewsArticle] {
        guard let apiKey = APIConfiguration.apiKey(for: .finnhub) else {
            throw NetworkError.missingAPIKey("Finnhub")
        }
        guard let url = URL(string: "\(baseURL)/news?category=\(category)&token=\(apiKey)") else {
            throw NetworkError.invalidURL
        }
        let dtos = try await HTTPClient.shared.getJSON([NewsDTO].self, url: url)
        return dtos.prefix(30).map { dto in
            MarketNewsArticle(
                id: String(dto.id),
                headline: dto.headline,
                summary: dto.summary,
                source: dto.source,
                url: dto.url,
                relatedSymbol: dto.related?.isEmpty == true ? nil : dto.related,
                publishedAt: Date(timeIntervalSince1970: dto.datetime),
                category: dto.category
            )
        }
    }

    func fetchEconomicCalendar() async throws -> [EconomicCalendarEvent] {
        guard let apiKey = APIConfiguration.apiKey(for: .finnhub) else {
            throw NetworkError.missingAPIKey("Finnhub")
        }
        guard let url = URL(string: "\(baseURL)/calendar/economic?token=\(apiKey)") else {
            throw NetworkError.invalidURL
        }
        let dto = try await HTTPClient.shared.getJSON(CalendarWrapperDTO.self, url: url)
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        df.timeZone = TimeZone(identifier: "UTC")

        return dto.economicCalendar.prefix(40).enumerated().compactMap { idx, item in
            guard let parsedDate = df.date(from: item.time) else { return nil }
            return EconomicCalendarEvent(
                id: "\(idx)-\(item.event)-\(item.time)",
                event: item.event,
                country: item.country,
                impact: item.impact,
                time: parsedDate,
                actual: item.actual.map { String($0) },
                estimate: item.estimate.map { String($0) },
                previous: item.prev.map { String($0) }
            )
        }
    }

    private struct NewsDTO: Decodable {
        let id: Int
        let category: String
        let datetime: TimeInterval
        let headline: String
        let related: String?
        let source: String
        let summary: String
        let url: String
    }

    private struct CalendarWrapperDTO: Decodable {
        let economicCalendar: [CalendarItemDTO]
    }

    private struct CalendarItemDTO: Decodable {
        let country: String
        let event: String
        let impact: String
        let time: String
        let actual: Double?
        let estimate: Double?
        let prev: Double?
    }
}
