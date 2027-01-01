import Foundation

enum PriceFormatter {
    static func format(_ value: Double, precision: Int = 2) -> String {
        let clamped = max(0, min(precision, 8))
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = clamped
        formatter.maximumFractionDigits = clamped
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.\(clamped)f", value)
    }

    static func currency(_ value: Double, code: String = "USD") -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "$%.2f", value)
    }

    static func signedPercent(_ value: Double) -> String {
        let prefix = value >= 0 ? "+" : ""
        return "\(prefix)\(String(format: "%.2f", value))%"
    }

    static func compactVolume(_ value: Double) -> String {
        let absVal = abs(value)
        switch absVal {
        case 1_000_000_000...:
            return String(format: "%.2fB", value / 1_000_000_000)
        case 1_000_000...:
            return String(format: "%.2fM", value / 1_000_000)
        case 1_000...:
            return String(format: "%.2fK", value / 1_000)
        default:
            return String(format: "%.2f", value)
        }
    }

    static func shortDateTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, HH:mm"
        return formatter.string(from: date)
    }
}
