import Foundation

/// Pure simulated trading engine. NEVER places real-money orders.
struct PaperTradingEngine: Codable, Sendable {
    var spotBook: SpotBook?
    var spot: SpotBook {
        get { spotBook ?? SpotBook() }
        set { spotBook = newValue }
    }
    var account: PaperAccount
    var openOrders: [PaperOrder] = []
    var positions: [PaperPosition] = []
    var closedTrades: [ClosedTradeRecord] = []

    var fee: Double { (account.feeBps ?? 0)/10000 }
    var slip: Double { (account.slippageBps ?? 0)/10000 }

    enum EngineError: LocalizedError {
        case insufficientBalance
        case invalidQuantity
        case invalidPrice
        case positionNotFound

        var errorDescription: String? {
            switch self {
            case .insufficientBalance: return "Insufficient virtual cash balance for this simulated order."
            case .invalidQuantity: return "Order quantity must be greater than zero."
            case .invalidPrice: return "Use positive prices with the stop on the loss side and target on the profit side."
            case .positionNotFound: return "Simulated position could not be found."
            }
        }
    }

    mutating func placeOrder(
        symbol: MarketSymbol,
        side: OrderSide,
        type: OrderType,
        quantity: Double,
        currentMarketPrice: Double,
        limitPrice: Double? = nil,
        stopLoss: Double? = nil,
        takeProfit: Double? = nil,
        leverage: Double = 1, fundingBps: Double = 0
    ) throws -> PaperOrder {
        guard currentMarketPrice.isFinite,currentMarketPrice > 0,(1...20).contains(leverage),(-10...10).contains(fundingBps) else { throw EngineError.invalidPrice }
        guard quantity.isFinite, quantity > 0 else { throw EngineError.invalidQuantity }
        let executionPrice = (type == .market ? currentMarketPrice * (side == .buy ? 1+slip : 1-slip) : (limitPrice ?? 0))
        guard executionPrice.isFinite, executionPrice > 0 else { throw EngineError.invalidPrice }

        let direction = side == .buy ? 1.0 : -1.0
        if let sl = stopLoss, !sl.isFinite || sl <= 0 || (executionPrice-sl)*direction <= 0 { throw EngineError.invalidPrice }
        if let tp = takeProfit, !tp.isFinite || tp <= 0 || (tp-executionPrice)*direction <= 0 { throw EngineError.invalidPrice }
        let requiredMargin = executionPrice * quantity * (1/leverage+fee)
        guard requiredMargin.isFinite,requiredMargin > 0,account.cashBalance >= requiredMargin else {
            throw EngineError.insufficientBalance
        }

        var order = PaperOrder(
            symbolID: symbol.id,
            ticker: symbol.ticker,
            side: side,
            type: type,
            quantity: quantity,
            limitPrice: limitPrice,
            stopLoss: stopLoss,
            takeProfit: takeProfit, leverage:leverage, fundingBps:fundingBps
        )

        if type == .market {
            fill(order: &order, at: executionPrice)
        } else {
            openOrders.append(order)
        }
        return order
    }

    mutating func cancelOrder(id: UUID) {
        if let idx = openOrders.firstIndex(where: { $0.id == id }) {
            openOrders.remove(at: idx)
        }
    }

    mutating func closePosition(id: UUID, at marketPrice: Double, reason: String = "Manual Close") throws -> ClosedTradeRecord {
        guard let idx = positions.firstIndex(where: { $0.id == id }) else {
            throw EngineError.positionNotFound
        }
        guard marketPrice.isFinite, marketPrice > 0 else { throw EngineError.invalidPrice }
        let pos = positions.remove(at: idx)
        let exit = marketPrice * (pos.side == .buy ? 1-slip : 1+slip)
        let fees = (pos.entryFee ?? 0) + exit*pos.quantity*fee
        let record = ClosedTradeRecord(
            symbolID: pos.symbolID,
            ticker: pos.ticker,
            side: pos.side,
            quantity: pos.quantity,
            entryPrice: pos.entryPrice,
            exitPrice: exit,
            exitReason: reason,
            openedAt: pos.openedAt, fees: fees, fundingCost:pos.funding(), lossLimit:pos.margin+(pos.entryFee ?? 0)
        )
        let notionalReturned = pos.margin + record.realizedPnL
        account.cashBalance += notionalReturned + (pos.entryFee ?? 0)
        account.realizedPnL += record.realizedPnL
        closedTrades.insert(record, at: 0)
        return record
    }

    /// Evaluates pending limit orders and open position Stop-Loss / Take-Profit levels on live ticks.
    mutating func processPriceTick(symbolID: String, price: Double) -> [ClosedTradeRecord] {
        guard price.isFinite,price > 0 else { return [] }
        // 1. Check pending limit orders
        var remainingOrders: [PaperOrder] = []
        for var order in openOrders {
            guard order.symbolID == symbolID, let limit = order.limitPrice else {
                remainingOrders.append(order)
                continue
            }
            let shouldFill = (order.side == .buy && price <= limit) || (order.side == .sell && price >= limit)
            if shouldFill, account.cashBalance >= limit * order.quantity * (1/(order.leverage ?? 1)+fee) {
                fill(order: &order, at: limit)
            } else {
                remainingOrders.append(order)
            }
        }
        openOrders = remainingOrders

        // 2. Check Stop-Loss / Take-Profit triggers
        var newlyClosed: [ClosedTradeRecord] = []
        let targets = positions.filter { $0.symbolID == symbolID }
        for pos in targets {
            if (pos.side == .buy ? price <= pos.liquidation() : price >= pos.liquidation()),
               let rec = try? closePosition(id:pos.id,at:price,reason:"Isolated liquidation") {
                newlyClosed.append(rec)
                continue
            }
            if let sl = pos.stopLoss {
                let hitSL = (pos.side == .buy && price <= sl) || (pos.side == .sell && price >= sl)
                if hitSL, let rec = try? closePosition(id: pos.id, at: price, reason: "Stop-Loss Hit") {
                    newlyClosed.append(rec)
                    continue
                }
            }
            if let tp = pos.takeProfit {
                let hitTP = (pos.side == .buy && price >= tp) || (pos.side == .sell && price <= tp)
                if hitTP, let rec = try? closePosition(id: pos.id, at: price, reason: "Take-Profit Hit") {
                    newlyClosed.append(rec)
                }
            }
        }
        return newlyClosed
    }

    func totalEquity(livePrices: [String: Double]) -> Double {
        let positionValue = positions.reduce(0.0) { sum, pos in
            let current = livePrices[pos.symbolID] ?? pos.entryPrice
            return sum + pos.margin + pos.unrealizedPnL(currentPrice: current)
        }
        return account.cashBalance + positionValue
    }

    func totalUnrealizedPnL(livePrices: [String: Double]) -> Double {
        positions.reduce(0.0) { sum, pos in
            let current = livePrices[pos.symbolID] ?? pos.entryPrice
            return sum + pos.unrealizedPnL(currentPrice: current)
        }
    }

    var winRatePercent: Double {
        guard !closedTrades.isEmpty else { return 0 }
        let wins = closedTrades.filter { $0.realizedPnL > 0 }.count
        return (Double(wins) / Double(closedTrades.count)) * 100.0
    }

    private mutating func fill(order: inout PaperOrder, at price: Double) {
        let cost = price * order.quantity
        account.cashBalance -= cost * (1/(order.leverage ?? 1)+fee)
        order.status = .filled
        order.filledPrice = price
        order.filledAt = Date()

        let position = PaperPosition(
            symbolID: order.symbolID,
            ticker: order.ticker,
            side: order.side,
            quantity: order.quantity,
            entryPrice: price,
            stopLoss: order.stopLoss,
            takeProfit: order.takeProfit, entryFee: cost*fee, leverage:order.leverage, fundingBps:order.fundingBps
        )
        positions.append(position)
    }

    static func calculatePositionSize(accountEquity: Double, riskPercent: Double, entryPrice: Double, stopLossPrice: Double) -> (units: Double, dollarRisk: Double, notional: Double) {
        let dollarRisk = accountEquity * (max(0, riskPercent) / 100.0)
        let perUnitRisk = abs(entryPrice - stopLossPrice)
        guard perUnitRisk > 0 else { return (0, dollarRisk, 0) }
        let units = dollarRisk / perUnitRisk
        return (units, dollarRisk, units * entryPrice)
    }

    static func calculateRiskReward(entry: Double, stopLoss: Double, takeProfit: Double) -> Double {
        let risk = abs(entry - stopLoss)
        let reward = abs(takeProfit - entry)
        guard risk > 0 else { return 0 }
        return reward / risk
    }
}
