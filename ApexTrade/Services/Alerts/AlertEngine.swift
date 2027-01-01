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
        guard quote.symbolID == rule.symbolID, quote.freshness == .realTime, rule.isEnabled else { return nil }
        guard rule.repeatAlert || rule.lastTriggeredAt == nil else { return nil }

        if rule.repeatAlert, let last = rule.lastTriggeredAt, Date().timeIntervalSince(last) < 60 { return nil }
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

        case .indicatorCrossAbove, .indicatorCrossBelow:
            guard let type = rule.indicatorType, !candles.isEmpty else { return nil }
            let output = TechnicalIndicators.compute(config:IndicatorConfig(type:type),candles:candles)
            guard let line = output.primary else { return nil }
            triggered = crosses(line,threshold:rule.threshold,above:rule.condition == .indicatorCrossAbove)
            description = "\(rule.symbolTicker) \(type.shortName) crossed \(rule.threshold)"
        case .customExpression:
            guard let expr = rule.customCondition?.uppercased(), !expr.isEmpty else { return nil }
            triggered = evaluateCustomExpression(expr, quote: quote, candles: candles)
            description = "\(rule.symbolTicker) matched custom rule: \(expr)"
        }

        guard triggered else { return nil }
        return AlertTriggerEvent(
            ruleID: rule.id,
            symbolTicker: rule.symbolTicker,
            message: rule.notes.isEmpty ? description : rule.notes,
            triggerPrice: quote.price
        )
    }

    static func crosses(_ line: [IndicatorSeriesPoint], threshold: Double, above: Bool) -> Bool {
        guard line.count >= 2 else { return false }
        let a = line[line.count-2].value, b = line[line.count-1].value
        return above ? a <= threshold && b > threshold : a >= threshold && b < threshold
    }

    static func evaluateCustomExpression(_ expression: String, quote: MarketQuote, candles: [Candle]) -> Bool {
        var metrics = MarketMetrics.values(candles)
        metrics["PRICE"] = quote.price
        metrics["CHANGE_PCT"] = quote.changePercent
        return MarketMetrics.matches(expression,metrics)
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
        content.title = "Trade World Alert • \(event.symbolTicker)"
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
