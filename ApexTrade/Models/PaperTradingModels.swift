import Foundation

enum OrderSide: String, Codable, CaseIterable, Identifiable, Sendable {
    case buy = "Buy"
    case sell = "Sell"
    var id: String { rawValue }
}

enum OrderType: String, Codable, CaseIterable, Identifiable, Sendable {
    case market = "Market"
    case limit = "Limit"
    var id: String { rawValue }
}

enum OrderStatus: String, Codable, Sendable {
    case pending = "Pending"
    case filled = "Filled"
    case cancelled = "Cancelled"
}

struct PaperAccount: Codable, Sendable {
    var feeBps: Double?
    var slippageBps: Double?
    var startingBalance: Double = 100_000.0
    var cashBalance: Double = 100_000.0
    var realizedPnL: Double = 0.0
    var createdAt: Date = Date()
}

struct PaperOrder: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var symbolID: String
    var ticker: String
    var side: OrderSide
    var type: OrderType
    var quantity: Double
    var limitPrice: Double?
    var stopLoss: Double?
    var takeProfit: Double?
    var leverage: Double?
    var fundingBps: Double?
    var status: OrderStatus = .pending
    var filledPrice: Double?
    var createdAt: Date = Date()
    var filledAt: Date?
}

struct PaperPosition: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var symbolID: String
    var ticker: String
    var side: OrderSide
    var quantity: Double
    var entryPrice: Double
    var stopLoss: Double?
    var takeProfit: Double?
    var entryFee: Double?
    var leverage: Double?
    var fundingBps: Double?
    var margin: Double { entryPrice * quantity / max(1,leverage ?? 1) }
    // Fixed demo rate per complete eight-hour holding interval, paid by longs.
    func funding(at date: Date = Date()) -> Double {
        let periods = floor(max(0,date.timeIntervalSince(openedAt))/28800)
        return periods * (fundingBps ?? 0)/10000 * entryPrice * quantity * (side == .buy ? 1 : -1)
    }
    func liquidation(at date: Date = Date()) -> Double {
        let collateral = (margin - funding(at:date))/quantity
        return max(0,side == .buy ? (entryPrice-collateral)/0.995 : (entryPrice+collateral)/1.005)
    }
    var openedAt: Date = Date()

    func unrealizedPnL(currentPrice: Double) -> Double {
        let delta = currentPrice - entryPrice
        return (side == .buy ? delta : -delta) * quantity - funding()
    }

    func unrealizedPnLPercent(currentPrice: Double) -> Double {
        let notional = entryPrice * quantity
        guard notional > 0 else { return 0 }
        return (unrealizedPnL(currentPrice: currentPrice) / notional) * 100.0
    }

    var riskRewardRatio: Double? {
        guard let sl = stopLoss, let tp = takeProfit else { return nil }
        let risk = abs(entryPrice - sl)
        let reward = abs(tp - entryPrice)
        guard risk > 0 else { return nil }
        return reward / risk
    }
}

struct ClosedTradeRecord: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var symbolID: String
    var ticker: String
    var side: OrderSide
    var quantity: Double
    var entryPrice: Double
    var exitPrice: Double
    var exitReason: String
    var openedAt: Date
    var fees: Double?
    var fundingCost: Double?
    var lossLimit: Double?
    var closedAt: Date = Date()

    var realizedPnL: Double {
        let delta = exitPrice - entryPrice
        return max(-(lossLimit ?? .infinity),(side == .buy ? delta : -delta) * quantity - (fees ?? 0) - (fundingCost ?? 0))
    }

    var realizedPnLPercent: Double {
        let notional = entryPrice * quantity
        guard notional > 0 else { return 0 }
        return (realizedPnL / notional) * 100.0
    }
}
