import Foundation

enum NetworkError: LocalizedError {
    case invalidURL
    case httpStatus(Int, String)
    case missingAPIKey(String)
    case decodingFailed(String)
    case noData

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid API request URL."
        case .httpStatus(let code, let body):
            return "Server returned HTTP \(code): \(body.prefix(160))"
        case .missingAPIKey(let provider):
            return "\(provider) API key is not configured. Add it in Settings → API Keys."
        case .decodingFailed(let details):
            return "Unable to parse market response: \(details)"
        case .noData:
            return "No market data returned for this symbol."
        }
    }
}

actor HTTPClient {
    static let shared = HTTPClient()
    private let session: URLSession

    private var pausedUntil: [String:Date] = [:]
    private var nextRequest: [String: Date] = [:]

    private func throttle(_ host: String) async throws {
        let spacing: Double = host.contains("gold-api.com") ? 1.5 : host.contains("kraken") ? 1.1 : host.contains("twelvedata") ? 8 : 0.25
        while let next = nextRequest[host], next > Date() {
            if let pause = pausedUntil[host], pause > Date() { throw NetworkError.httpStatus(429,"Retry later") }
            try await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow)))
        }
        try Task.checkCancellation()
        nextRequest[host] = Date().addingTimeInterval(spacing)
    }

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 7
        config.timeoutIntervalForResource = 12
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    func getData(url: URL, headers: [String: String] = [:]) async throws -> Data {
        let host = url.host ?? ""
        try await throttle(host)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        for (k, v) in headers {
            request.setValue(v, forHTTPHeaderField: k)
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.noData
        }
        guard (200...299).contains(http.statusCode) else {
            if [418,429].contains(http.statusCode) {
                let pause = Double(http.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 60
                nextRequest[host] = Date().addingTimeInterval(max(1, pause))
                pausedUntil[host] = nextRequest[host]
            }
            let text = HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
            throw NetworkError.httpStatus(http.statusCode, text)
        }
        return data
    }

    func getJSON<T: Decodable>(_ type: T.Type, url: URL, headers: [String: String] = [:]) async throws -> T {
        let data = try await getData(url: url, headers: headers)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw NetworkError.decodingFailed(error.localizedDescription)
        }
    }
}
