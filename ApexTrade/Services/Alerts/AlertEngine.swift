import Foundation
import UserNotifications

/// Evaluates price, percentage change, indicator, and custom alerts locally and dispatches iOS notifications.
/// Respects iOS background execution rules via BGAppRefreshTask scheduling from ApexTradeApp.
enum AlertEngine {

    static func evaluate(
        rule: PriceAlertRule,
        quote: MarketQuote,
        candles: [Candle] = []
    ) -> AlertTriggerEvent? {
        guard rule.isEnabled else { return nil }
        guard rule.repeatAlert || rule.lastTriggeredAt == nil else { return nil }

        let triggered: Bool
        let description: String

        switch rule.condition {
        case .priceAbove:
            triggered = quote.price >= rule.threshold
            description = "\(rule.symbolTicker) crossed above \(PriceFormatter.format(rule.threshold))"

        case .priceBelow:
            triggered = quote.price <= rule.threshold
            description = "\(rule.symbolTicker) crossed below \(PriceFormatter.format(rule.threshold))"

        case .percentChangeUp:
            triggered = quote.changePercent >= rule.threshold
            description = "\(rule.symbolTicker) gained \(PriceFormatter.signedPercent(quote.changePercent))"

        case .percentChangeDown:
            triggered = quote.changePercent <= -abs(rule.threshold)
            description = "\(rule.symbolTicker) dropped \(PriceFormatter.signedPercent(quote.changePercent))"

        case .indicatorCrossAbove:
            guard let indType = rule.indicatorType, !candles.isEmpty else { return nil }
            let cfg = IndicatorConfig(type: indType)
            let out = TechnicalIndicators.compute(config: cfg, candles: candles)
            guard let lastVal = out.series["main"]?.last?.value else { return nil }
            triggered = lastVal >= rule.threshold
            description = "\(rule.symbolTicker) \(indType.shortName) reached \(String(format: "%.2f", lastVal)) (>= \(rule.threshold))"

        case .indicatorCrossBelow:
            guard let indType = rule.indicatorType, !candles.isEmpty else { return nil }
            let cfg = IndicatorConfig(type: indType)
            let out = TechnicalIndicators.compute(config: cfg, candles: candles)
            guard let lastVal = out.series["main"]?.last?.value else { return nil }
            triggered = lastVal <= rule.threshold
            description = "\(rule.symbolTicker) \(indType.shortName) dropped to \(String(format: "%.2f", lastVal)) (<= \(rule.threshold))"

        case .customExpression:
            guard let expr = rule.customCondition?.uppercased(), !expr.isEmpty else { return nil }
            triggered = evaluateCustomExpression(expr, quote: quote, candles: candles)
            description = "\(rule.symbolTicker) matched custom rule: \(expr)"
        }

        guard triggered else { return nil }
        return AlertTriggerEvent(
            ruleID: rule.id,
            symbolTicker: rule.symbolTicker,
            message: description,
            triggerPrice: quote.price
        )
    }

    /// Supports simple expressions combining PRICE, CHANGE_PCT, and RSI with AND/OR clauses.
    /// Example: "RSI < 30 AND PRICE > 50000"
    static func evaluateCustomExpression(_ expression: String, quote: MarketQuote, candles: [Candle]) -> Bool {
        let orBranches = expression.components(separatedBy: " OR ")
        let rsiValue = candles.count >= 15
            ? (TechnicalIndicators.rsi(candles.map(\.close), period: 14).last ?? nil)
            : nil

        for branch in orBranches {
            let andClauses = branch.components(separatedBy: " AND ")
            let branchMatches = andClauses.allSatisfy { rawClause in
                let parts = rawClause.trimmingCharacters(in: .whitespaces).split(separator: " ")
                guard parts.count == 3, let rhs = Double(parts[2]) else { return false }
                let metricName = String(parts[0])
                let op = String(parts[1])

                let lhs: Double?
                switch metricName {
                case "PRICE": lhs = quote.price
                case "CHANGE_PCT": lhs = quote.changePercent
                case "RSI": lhs = rsiValue
                default: lhs = nil
                }
                guard let value = lhs else { return false }

                switch op {
                case ">": return value > rhs
                case ">=": return value >= rhs
                case "<": return value < rhs
                case "<=": return value <= rhs
                default: return false
                }
            }
            if branchMatches { return true }
        }
        return false
    }

    static func requestNotificationPermission() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            AppLogger.alerts.error("Notification permission request failed: \(error.localizedDescription)")
            return false
        }
    }

    static func postLocalNotification(for event: AlertTriggerEvent) {
        let content = UNMutableNotificationContent()
        content.title = "ApexTrade Alert • \(event.symbolTicker)"
        content.body = "\(event.message) (@ \(PriceFormatter.format(event.triggerPrice)))"
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: event.id.uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                AppLogger.alerts.error("Failed to post alert notification: \(error.localizedDescription)")
            }
        }
    }
}
