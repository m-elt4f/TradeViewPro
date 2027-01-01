import Foundation

enum AlertConditionType: String, Codable, CaseIterable, Identifiable, Sendable {
    case priceAbove = "Price Above"
    case priceBelow = "Price Below"
    case percentChangeUp = "% Change Up"
    case percentChangeDown = "% Change Down"
    case indicatorCrossAbove = "Indicator Above"
    case indicatorCrossBelow = "Indicator Below"
    case customExpression = "Custom Condition"

    var id: String { rawValue }
}

struct PriceAlertRule: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var symbolID: String
    var symbolTicker: String
    var condition: AlertConditionType
    var threshold: Double
    var indicatorType: IndicatorType?
    var indicatorPeriod: Int?
    /// Simple custom condition syntax, e.g. "RSI < 30 AND PRICE > 50000"
    var customCondition: String?
    var isEnabled: Bool = true
    var repeatAlert: Bool = false
    var notes: String = ""
    var createdAt: Date = Date()
    var lastTriggeredAt: Date?
    var technical: Bool { condition == .indicatorCrossAbove || condition == .indicatorCrossBelow || condition == .customExpression }
}

struct AlertTriggerEvent: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var ruleID: UUID
    var symbolTicker: String
    var message: String
    var triggerPrice: Double
    var triggeredAt: Date = Date()
    var wasRead: Bool = false
}
