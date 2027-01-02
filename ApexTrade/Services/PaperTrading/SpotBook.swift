import Foundation

extension MarketQuote {
    func tradable(at now: Date = Date()) -> Bool {
        guard let market = SymbolCatalog.symbol(forID:symbolID),market.id == symbolID,
              market.streams,["USD","USDT"].contains(market.quoteCurrency) else { return false }
        return freshness == .realTime && (-2..<60).contains(now.timeIntervalSince(timestamp)) && price.isFinite && price > 0 && price < 1e15 && high.isFinite && low.isFinite && low > 0 && low <= price && price <= high && volume.isFinite && volume >= 0
    }
}

struct SpotBook: Codable,Sendable {
    struct Lot: Codable,Sendable,Identifiable {
        let id: String
        let ticker: String
        var units: Double = 0
        var cost: Double = 0
        var average: Double { units > 0 ? cost/units:0 }
    }
    var cash = 100000.0
    var realized = 0.0
    var fees = 0.0
    var lots = [String:Lot]()
    var orders = [PaperOrder]()
    var history = [PaperOrder]()
    static let fee = 0.001
    static let slip = 0.0002
    enum Issue: String,LocalizedError {
        case quote = "A recent trade in USD or USDT is required."
        case size = "Check quantity, limit and available balance."
        var errorDescription: String? { rawValue }
    }

    func reserved(_ id:String?) -> Double {
        orders.reduce(0) { sum,o in
            if let id { return sum + (o.symbolID == id && o.side == .sell ? o.quantity:0) }
            return sum + (o.side == .buy ? o.quantity*(o.limitPrice ?? 0)*(1+Self.fee):0)
        }
    }
    mutating func submit(_ s:MarketSymbol,side:OrderSide,units:Double,limit:Double?,quote:MarketQuote?) throws {
        guard let quote,quote.symbolID == s.id,quote.tradable() else { throw Issue.quote }
        let price = quote.price * (side == .buy ? 1+Self.slip:1-Self.slip)
        let bound = limit ?? price
        let debit = units*bound*(1+Self.fee)
        guard units.isFinite,units > 0,bound.isFinite,bound > 0,debit.isFinite,debit > 0,
              side == .buy ? debit <= cash-reserved(nil) : units <= (lots[s.id]?.units ?? 0)-reserved(s.id)
        else { throw Issue.size }
        let order = PaperOrder(symbolID:s.id,ticker:s.ticker,side:side,type:limit == nil ? .market:.limit,quantity:units,limitPrice:limit)
        if let limit,side == .buy ? price > limit:price < limit { orders.append(order) }
        else { fill(order,price) }
    }
    mutating func cancel(_ id:UUID) {
        guard let i = orders.firstIndex(where:{ $0.id == id }) else { return }
        var order = orders.remove(at:i)
        order.status = .cancelled
        history.insert(order,at:0)
    }
    mutating func observe(_ q:MarketQuote) {
        guard q.tradable() else { return }
        var pending = [PaperOrder]()
        for o in orders {
            if o.symbolID == q.symbolID,let limit = o.limitPrice,q.timestamp >= o.createdAt,
               o.side == .buy ? q.price <= limit:q.price >= limit { fill(o,limit) }
            else { pending.append(o) }
        }
        orders = pending
    }
    private mutating func fill(_ ticket: PaperOrder,_ price:Double) {
        var o = ticket
        let amount = price*o.quantity
        let fee = amount*Self.fee
        var lot = lots[o.symbolID] ?? Lot(id:o.symbolID,ticker:o.ticker)
        if o.side == .buy {
            cash -= amount+fee
            lot.cost += amount+fee
            lot.units += o.quantity
        } else {
            let basis = o.quantity*lot.average
            realized += amount-fee-basis
            cash += amount-fee
            lot.units -= o.quantity
            lot.cost -= basis
        }
        fees += fee
        lots[o.symbolID] = lot.units > 0 ? lot:nil
        o.filledAt = Date()
        o.filledPrice = price
        o.status = .filled
        history.insert(o,at:0)
    }
}
