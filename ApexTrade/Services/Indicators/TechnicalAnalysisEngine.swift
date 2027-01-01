import Foundation

/// Aggregates real indicator outputs into a structured Buy / Neutral / Sell technical rating summary.
enum TechnicalAnalysisEngine {
    static func analyze(symbolID: String, timeframe: Timeframe, candles: [Candle]) -> TechnicalAnalysisSummary? {
        guard candles.count >= 55, let lastClose = candles.last?.close else {
            return nil
        }
        let closes = candles.map(\.close)
        var maSignals: [TechnicalSignalItem] = []
        var oscSignals: [TechnicalSignalItem] = []

        // Moving Averages
        for period in [10, 20, 50, 100, 200] where closes.count >= period {
            if let s = TechnicalIndicators.sma(closes, period: period).last ?? nil {
                let action: SignalRating = lastClose > s ? .buy : (lastClose < s ? .sell : .neutral)
                maSignals.append(TechnicalSignalItem(name: "SMA (\(period))", category: "Moving Averages", valueText: PriceFormatter.format(s), action: action))
            }
            if let e = TechnicalIndicators.ema(closes, period: period).last ?? nil {
                let action: SignalRating = lastClose > e ? .buy : (lastClose < e ? .sell : .neutral)
                maSignals.append(TechnicalSignalItem(name: "EMA (\(period))", category: "Moving Averages", valueText: PriceFormatter.format(e), action: action))
            }
        }

        // RSI
        if let rsiVal = TechnicalIndicators.rsi(closes, period: 14).last ?? nil {
            let action: SignalRating = rsiVal < 30 ? .buy : (rsiVal > 70 ? .sell : .neutral)
            oscSignals.append(TechnicalSignalItem(name: "RSI (14)", category: "Oscillators", valueText: String(format: "%.2f", rsiVal), action: action))
        }

        // MACD
        let macdRes = TechnicalIndicators.macd(closes)
        if let m = macdRes.macd.last ?? nil, let s = macdRes.signal.last ?? nil {
            let action: SignalRating = m > s ? .buy : (m < s ? .sell : .neutral)
            oscSignals.append(TechnicalSignalItem(name: "MACD (12,26,9)", category: "Oscillators", valueText: String(format: "%.4f", m), action: action))
        }

        // Stochastic
        let stoch = TechnicalIndicators.stochastic(candles)
        if let k = stoch.k.last ?? nil {
            let action: SignalRating = k < 20 ? .buy : (k > 80 ? .sell : .neutral)
            oscSignals.append(TechnicalSignalItem(name: "Stochastic %K", category: "Oscillators", valueText: String(format: "%.2f", k), action: action))
        }

        // CCI
        if let cciVal = TechnicalIndicators.cci(candles, period: 20).last ?? nil {
            let action: SignalRating = cciVal < -100 ? .buy : (cciVal > 100 ? .sell : .neutral)
            oscSignals.append(TechnicalSignalItem(name: "CCI (20)", category: "Oscillators", valueText: String(format: "%.2f", cciVal), action: action))
        }

        // ADX
        let adxRes = TechnicalIndicators.adx(candles, period: 14)
        if let adxVal = adxRes.adx.last ?? nil,
           let pdi = adxRes.plusDI.last ?? nil,
           let mdi = adxRes.minusDI.last ?? nil {
            let action: SignalRating
            if adxVal < 20 { action = .neutral }
            else { action = pdi > mdi ? .buy : .sell }
            oscSignals.append(TechnicalSignalItem(name: "ADX (14)", category: "Oscillators", valueText: String(format: "%.2f", adxVal), action: action))
        }

        // MFI
        if let mfiVal = TechnicalIndicators.mfi(candles, period: 14).last ?? nil {
            let action: SignalRating = mfiVal < 20 ? .buy : (mfiVal > 80 ? .sell : .neutral)
            oscSignals.append(TechnicalSignalItem(name: "MFI (14)", category: "Oscillators", valueText: String(format: "%.2f", mfiVal), action: action))
        }

        let all = maSignals + oscSignals
        let buyCount = all.filter { $0.action == .buy || $0.action == .strongBuy }.count
        let sellCount = all.filter { $0.action == .sell || $0.action == .strongSell }.count
        let neutralCount = all.count - buyCount - sellCount

        return TechnicalAnalysisSummary(
            symbolID: symbolID,
            timeframe: timeframe,
            computedAt: Date(),
            overallRating: rating(for: all),
            buyCount: buyCount,
            neutralCount: neutralCount,
            sellCount: sellCount,
            movingAverageRating: rating(for: maSignals),
            oscillatorRating: rating(for: oscSignals),
            signals: all
        )
    }

    private static func rating(for items: [TechnicalSignalItem]) -> SignalRating {
        guard !items.isEmpty else { return .neutral }
        let avg = Double(items.reduce(0) { $0 + $1.action.score }) / Double(items.count)
        switch avg {
        case 0.55...: return .strongBuy
        case 0.15..<0.55: return .buy
        case -0.15...0.15: return .neutral
        case -0.55 ..< -0.15: return .sell
        default: return .strongSell
        }
    }
}
