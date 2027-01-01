import Foundation

/// Resolves API credentials strictly from Keychain first, then optional build-time Info.plist xcconfig values.
enum APIConfiguration {
    static func apiKey(for key: KeychainStore.KeyName) -> String? {
        if let saved = KeychainStore.read(key: key), !saved.isEmpty {
            return saved
        }
        if let plistValue = Bundle.main.object(forInfoDictionaryKey: key.rawValue) as? String {
            let trimmed = plistValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, !trimmed.hasPrefix("$(") {
                return trimmed
            }
        }
        return nil
    }

    static var hasTwelveDataKey: Bool { apiKey(for: .twelveData) != nil }
    static var hasFinnhubKey: Bool { apiKey(for: .finnhub) != nil }
    static var hasPolygonKey: Bool { apiKey(for: .polygon) != nil }
}
