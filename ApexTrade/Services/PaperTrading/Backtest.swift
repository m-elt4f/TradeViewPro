import Foundation

struct Backtest: Sendable {
    var equity: [Double] = []
    var profits: [Double] = []
    var drawdown = 0.0
    var winRate: Double { profits.isEmpty ? 0 : Double(profits.filter { $0 > 0 }.count)/Double(profits.count)*100 }
    var profitFactor: Double? {
        let loss = -profits.filter { $0 < 0 }.reduce(0,+)
        return loss > 0 ? profits.filter { $0 > 0 }.reduce(0,+)/loss : nil
    }

    static func run(_ bars: [Candle], signal: String, balance: Double, fees: Double, slip: Double,
                    allocation: Double) throws -> Backtest {
        guard bars.count >= 2, balance.isFinite, balance > 0, (0...1000).contains(fees),
              (0...1000).contains(slip), (1...100).contains(allocation) else { throw NetworkError.noData }
        let flags = try Formula.evaluate(signal,on:bars)
        guard flags.dropLast().contains(where:{ $0 != nil }) else { throw Formula.Issue.invalid("Insufficient history") }
        var report = Backtest()
        let commission = fees / 10000, impact = slip / 10000
        var cash = balance, high = balance, units = 0.0, entryCost = 0.0
        report.equity.append(balance)
        func exit(_ price: Double) {
            let proceeds = units * price * (1-impact) * (1-commission)
            cash += proceeds
            report.profits.append(proceeds-entryCost)
            units = 0
        }
        for i in bars.indices.dropFirst() {
            let bar = bars[i]
            if let target = flags[i-1] {
                if units == 0 && target > 0 {
                    entryCost = cash * allocation / 100
                    units = entryCost / (bar.open * (1+impact) * (1+commission))
                    cash -= entryCost
                } else if units > 0 && target <= 0 { exit(bar.open) }
            }
            if i == bars.count-1 && units > 0 { exit(bar.close) }
            let value = cash + units * bar.close
            report.equity.append(value)
            high = max(high,value)
            report.drawdown = max(report.drawdown,(high-value)/high*100)
        }
        return report
    }
}
