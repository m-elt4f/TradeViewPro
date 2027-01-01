import Foundation

/// Atomic local JSON persistence store for user state, watchlists, layouts, drawings, alerts, journal, and caches.
actor LocalStore {
    static let shared = LocalStore()

    private let baseDirectory: URL
    private let cacheDirectory: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(namespace: String = "ApexTrade") {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        let caches = fm.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory

        self.baseDirectory = appSupport.appendingPathComponent(namespace, isDirectory: true)
        self.cacheDirectory = caches.appendingPathComponent(namespace, isDirectory: true)

        try? fm.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        try? fm.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    func save<T: Encodable>(_ value: T, key: String, isCache: Bool = false) throws {
        let dir = isCache ? cacheDirectory : baseDirectory
        let url = dir.appendingPathComponent("\(sanitized(key)).json")
        let data = try encoder.encode(value)
        try data.write(to: url, options: .atomic)
    }

    func load<T: Decodable>(_ type: T.Type, key: String, isCache: Bool = false) -> T? {
        let dir = isCache ? cacheDirectory : baseDirectory
        let url = dir.appendingPathComponent("\(sanitized(key)).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    func delete(key: String, isCache: Bool = false) {
        let dir = isCache ? cacheDirectory : baseDirectory
        let url = dir.appendingPathComponent("\(sanitized(key)).json")
        try? FileManager.default.removeItem(at: url)
    }

    func clearCache() {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) else {
            return
        }
        for url in items {
            try? fm.removeItem(at: url)
        }
    }

    func cacheSizeBytes() -> Int64 {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        return items.reduce(0) { sum, url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return sum + Int64(size)
        }
    }

    private func sanitized(_ key: String) -> String {
        key.replacingOccurrences(of: "[^a-zA-Z0-9._-]", with: "_", options: .regularExpression)
    }
}
