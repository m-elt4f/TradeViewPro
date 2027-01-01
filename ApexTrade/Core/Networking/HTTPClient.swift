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

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        config.waitsForConnectivity = true
        self.session = URLSession(configuration: config)
    }

    func getData(url: URL, headers: [String: String] = [:]) async throws -> Data {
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
            let text = String(data: data, encoding: .utf8) ?? ""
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
