import Foundation

enum PriceFormatter {
    static func format(_ value: Double, precision: Int = 2) -> String {
        let clamped = max(0, min(precision, 8))
        return value.formatted(.number.precision(.fractionLength(clamped)))
    }

    static func currency(_ value: Double, code: String = "USD") -> String {
        value.formatted(.currency(code:code).precision(.fractionLength(2)))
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
