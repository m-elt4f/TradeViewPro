import Foundation
import Security

/// Secure Keychain wrapper for storing user-supplied market data API keys locally on device.
enum KeychainStore {
    private static let service = "com.apextrade.personal.apikeys"

    enum KeyName: String, CaseIterable, Identifiable {
        case twelveData = "TWELVEDATA_API_KEY"
        case finnhub = "FINNHUB_API_KEY"
        case polygon = "POLYGON_API_KEY"

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .twelveData: return "Twelve Data API Key"
            case .finnhub: return "Finnhub API Key"
            case .polygon: return "Polygon.io API Key (Optional)"
            }
        }
    }

    static func save(_ value: String, for key: KeyName) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return delete(key: key)
        }
        let data = Data(trimmed.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]
        SecItemDelete(query as CFDictionary)

        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        return status == errSecSuccess
    }

    static func read(key: KeyName) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func delete(key: KeyName) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
