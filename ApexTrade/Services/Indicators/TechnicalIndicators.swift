import Foundation

/// Pure-Swift, allocation-conscious mathematical library for local technical indicators.
/// Every calculation operates strictly on real OHLCV candle data.
enum TechnicalIndicators {

    // Only called for a still-forming final bar. History installs, rollovers and config edits rebuild.
    static func reviseEMA(_ config:IndicatorConfig,rows:[Candle],prior:IndicatorOutput) -> IndicatorOutput? {
        guard config.type == .ema,prior.configID == config.id,let current = rows.last,
              var line = prior.series["main"],line.count >= 2,
              line.last?.time == current.timestamp.timeIntervalSince1970 else { return nil }
        let period = max(1,Int(config.parameters["period"] ?? 20))
        let previous = line[line.count-2].value
        let value = (current.close-previous)*(2/Double(period+1))+previous
        line[line.count-1] = IndicatorSeriesPoint(time:current.timestamp.timeIntervalSince1970,value:value)
        return IndicatorOutput(config:config,series:["main":line])
    }

    static func reviseRSI(_ config:IndicatorConfig,rows:[Candle],prior:IndicatorOutput) -> IndicatorOutput? {
        guard config.type == .rsi,prior.configID == config.id,let current = rows.last,
              let seed = prior.closedRSI,seed.period == max(2,Int(config.parameters["period"] ?? 14)),
              rows.count >= 2,rows[rows.count-2].close == seed.close,
              var line = prior.series["main"],line.last?.time == current.timestamp.timeIntervalSince1970 else { return nil }
        line[line.count-1] = IndicatorSeriesPoint(time:current.timestamp.timeIntervalSince1970,value:seed.revising(current.close))
        var result = IndicatorOutput(config:config,series:["main":line])
        result.closedRSI = seed
        return result
    }

    static func compute(config: IndicatorConfig, candles: [Candle]) -> IndicatorOutput {
        if config.type == .custom,config.script != nil {
            return (try? ChartScript.run(config,on:candles).output) ?? IndicatorOutput(config:config)
        }
        guard !candles.isEmpty else {
            return IndicatorOutput(config: config)
        }
        let p = config.parameters
        let closes = candles.map(\.close)
        let times = candles.map { $0.timestamp.timeIntervalSince1970 }

        switch config.type {
        case .sma:
            let period = max(1, Int(p["period"] ?? 20))
            let values = sma(closes, period: period)
            return IndicatorOutput(config: config, series: ["main": zipSeries(times, values)])

        case .ema:
            let period = max(1, Int(p["period"] ?? 20))
            let values = ema(closes, period: period)
            return IndicatorOutput(config: config, series: ["main": zipSeries(times, values)])

        case .wma:
            let period = max(1, Int(p["period"] ?? 20))
            let values = wma(closes, period: period)
            return IndicatorOutput(config: config, series: ["main": zipSeries(times, values)])

        case .vwma:
            let period = max(1, Int(p["period"] ?? 20))
            let values = vwma(candles, period: period)
            return IndicatorOutput(config: config, series: ["main": zipSeries(times, values)])

        case .bollingerBands:
            let period = max(2, Int(p["period"] ?? 20))
            let stdMult = p["stdDev"] ?? 2.0
            let bb = bollingerBands(closes, period: period, stdDevMultiplier: stdMult)
            return IndicatorOutput(config: config, series: [
                "upper": zipSeries(times, bb.upper),
                "middle": zipSeries(times, bb.middle),
                "lower": zipSeries(times, bb.lower)
            ])

        case .ichimoku:
            let tenkan = max(1, Int(p["tenkan"] ?? 9))
            let kijun = max(1, Int(p["kijun"] ?? 26))
            let senkouB = max(1, Int(p["senkouB"] ?? 52))
            let ichi = ichimoku(candles, tenkanPeriod: tenkan, kijunPeriod: kijun, senkouBPeriod: senkouB, displacement: max(1,Int(p["displacement"] ?? 26)))
            return IndicatorOutput(config: config, series: [
                "tenkan": zipSeries(times, ichi.tenkan),
                "kijun": zipSeries(times, ichi.kijun),
                "senkouA": zipSeries(times, ichi.senkouA),
                "senkouB": zipSeries(times, ichi.senkouB),
                "chikou": zipSeries(times, ichi.chikou)
            ])

        case .vwap:
            let values = vwap(candles)
            return IndicatorOutput(config: config, series: ["main": zipSeries(times, values)])

        case .parabolicSAR:
            let step = p["step"] ?? 0.02
            let maxStep = p["maxStep"] ?? 0.2
            let values = parabolicSAR(candles, step: step, maxStep: maxStep)
            return IndicatorOutput(config: config, series: ["main": zipSeries(times, values)])

        case .supertrend:
            let period = max(1, Int(p["period"] ?? 10))
            let mult = p["multiplier"] ?? 3.0
            let st = supertrend(candles, period: period, multiplier: mult)
            return IndicatorOutput(config: config, series: [
                "main": zipSeries(times, st.line),
                "direction": zipSeries(times, st.direction)
            ])

        case .fibonacci:
            let lookback = max(5, Int(p["lookback"] ?? 100))
            let levels = fibonacciLevels(candles, lookback: lookback)
            return IndicatorOutput(config: config, horizontalLevels: levels)

        case .pivotPoints:
            let levels = pivotPoints(candles)
            return IndicatorOutput(config: config, horizontalLevels: levels)

        case .volumeProfile:
            let bins = max(6, Int(p["bins"] ?? 24))
            let lookback = max(10, Int(p["lookback"] ?? 120))
            let vp = volumeProfile(candles, binCount: bins, lookback: lookback)
            return IndicatorOutput(config: config, volumeBins: vp)

        case .rsi:
            let period = max(2, Int(p["period"] ?? 14))
            var seed:RSICloseState?
            let values = rsiSeries(closes, period:period) { seed = $0 }
            var output = IndicatorOutput(config:config,series:["main":zipSeries(times,values)])
            output.closedRSI = seed
            return output

        case .macd:
            let fast = max(1, Int(p["fast"] ?? 12))
            let slow = max(fast + 1, Int(p["slow"] ?? 26))
            let sig = max(1, Int(p["signal"] ?? 9))
            let result = macd(closes, fast: fast, slow: slow, signalPeriod: sig)
            return IndicatorOutput(config: config, series: [
                "macd": zipSeries(times, result.macd),
                "signal": zipSeries(times, result.signal),
                "histogram": zipSeries(times, result.histogram)
            ])

        case .stochastic:
            let kPeriod = max(1, Int(p["kPeriod"] ?? 14))
            let dPeriod = max(1, Int(p["dPeriod"] ?? 3))
            let smooth = max(1, Int(p["smooth"] ?? 3))
            let st = stochastic(candles, kPeriod: kPeriod, dPeriod: dPeriod, smooth: smooth)
            return IndicatorOutput(config: config, series: [
                "k": zipSeries(times, st.k),
                "d": zipSeries(times, st.d)
            ])

        case .stochRSI:
            let rsiP = max(2, Int(p["rsiPeriod"] ?? 14))
            let stochP = max(2, Int(p["stochPeriod"] ?? 14))
            let kS = max(1, Int(p["kSmooth"] ?? 3))
            let dS = max(1, Int(p["dSmooth"] ?? 3))
            let sr = stochasticRSI(closes, rsiPeriod: rsiP, stochPeriod: stochP, kSmooth: kS, dSmooth: dS)
            return IndicatorOutput(config: config, series: [
                "k": zipSeries(times, sr.k),
                "d": zipSeries(times, sr.d)
            ])

        case .atr:
            let period = max(1, Int(p["period"] ?? 14))
            let values = atr(candles, period: period)
            return IndicatorOutput(config: config, series: ["main": zipSeries(times, values)])

        case .adx:
            let period = max(2, Int(p["period"] ?? 14))
            let result = adx(candles, period: period)
            return IndicatorOutput(config: config, series: [
                "adx": zipSeries(times, result.adx),
                "plusDI": zipSeries(times, result.plusDI),
                "minusDI": zipSeries(times, result.minusDI)
            ])

        case .cci:
            let period = max(2, Int(p["period"] ?? 20))
            let values = cci(candles, period: period)
            return IndicatorOutput(config: config, series: ["main": zipSeries(times, values)])

        case .obv:
            let values = obv(candles)
            return IndicatorOutput(config: config, series: ["main": zipSeries(times, values)])

        case .mfi:
            let period = max(2, Int(p["period"] ?? 14))
            let values = mfi(candles, period: period)
            return IndicatorOutput(config: config, series: ["main": zipSeries(times, values)])
        default: return extra(config,candles)
        }
    }

    // MARK: - 1. SMA
    static func sma(_ values: [Double], period: Int) -> [Double?] {
        guard period > 0, values.count >= period else {
            return Array(repeating: nil, count: values.count)
        }
        var out = Array<Double?>(repeating: nil, count: values.count)
        var sum = 0.0
        for i in 0..<values.count {
            sum += values[i]
            if i >= period { sum -= values[i - period] }
            if i >= period - 1 { out[i] = sum / Double(period) }
        }
        return out
    }

    // MARK: - 2. EMA
    static func ema(_ values: [Double], period: Int) -> [Double?] {
        guard period > 0, values.count >= period else {
            return Array(repeating: nil, count: values.count)
        }
        let k = 2.0 / Double(period + 1)
        return values.withUnsafeBufferPointer { source in
            var out = Array<Double?>(repeating:nil,count:source.count)
            var previous = 0.0
            var i = 0
            while i < period { previous += source[i]; i += 1 }
            previous /= Double(period)
            out.withUnsafeMutableBufferPointer { result in
                result[period-1] = previous
                while i < source.count {
                    previous = (source[i]-previous)*k+previous
                    result[i] = previous
                    i += 1
                }
            }
            return out
        }
    }

    // MARK: - 3. WMA
    static func wma(_ values: [Double], period: Int) -> [Double?] {
        guard period > 0, values.count >= period else {
            return Array(repeating: nil, count: values.count)
        }
        var out = Array<Double?>(repeating: nil, count: values.count)
        let denominator = Double(period * (period + 1) / 2)
        for i in (period - 1)..<values.count {
            var weightedSum = 0.0
            for j in 0..<period {
                weightedSum += values[i - period + 1 + j] * Double(j + 1)
            }
            out[i] = weightedSum / denominator
        }
        return out
    }

    // MARK: - 4. VWMA
    static func vwma(_ candles: [Candle], period: Int) -> [Double?] {
        guard period > 0, candles.count >= period else {
            return Array(repeating: nil, count: candles.count)
        }
        var out = Array<Double?>(repeating: nil, count: candles.count)
        for i in (period - 1)..<candles.count {
            var pv = 0.0
            var vol = 0.0
            for j in (i - period + 1)...i {
                pv += candles[j].close * candles[j].volume
                vol += candles[j].volume
            }
            out[i] = vol > 0 ? pv / vol : nil
        }
        return out
    }

    // MARK: - 5. RSI (Wilder's Smoothing)
    static func rsi(_ values:[Double],period:Int = 14) -> [Double?] {
        rsiSeries(values,period:period) { _ in }
    }

    private static func rsiSeries(_ values:[Double],period:Int,closed:(RSICloseState)->Void) -> [Double?] {
        guard values.count > period else {
            return Array(repeating: nil, count: values.count)
        }
        var out = Array<Double?>(repeating: nil, count: values.count)
        var avgGain = 0.0
        var avgLoss = 0.0
        for i in 1...period {
            let delta = values[i] - values[i - 1]
            if delta >= 0 { avgGain += delta } else { avgLoss += -delta }
        }
        avgGain /= Double(period)
        avgLoss /= Double(period)
        out[period] = avgLoss == 0 ? 100.0 : 100.0 - (100.0 / (1.0 + avgGain / avgLoss))

        for i in (period + 1)..<values.count {
            if i == values.count-1 {
                closed(RSICloseState(period:period,gain:avgGain,loss:avgLoss,close:values[i-1]))
            }
            let delta = values[i] - values[i - 1]
            let gain = max(delta, 0)
            let loss = max(-delta, 0)
            avgGain = ((avgGain * Double(period - 1)) + gain) / Double(period)
            avgLoss = ((avgLoss * Double(period - 1)) + loss) / Double(period)
            out[i] = avgLoss == 0 ? 100.0 : 100.0 - (100.0 / (1.0 + avgGain / avgLoss))
        }
        return out
    }

    // MARK: - 6. MACD
    static func macd(_ values: [Double], fast: Int = 12, slow: Int = 26, signalPeriod: Int = 9)
    -> (macd: [Double?], signal: [Double?], histogram: [Double?]) {
        let fastEMA = ema(values, period: fast)
        let slowEMA = ema(values, period: slow)
        var macdLine = Array<Double?>(repeating: nil, count: values.count)
        for i in 0..<values.count {
            if let f = fastEMA[i], let s = slowEMA[i] {
                macdLine[i] = f - s
            }
        }
        let validMACD = macdLine.compactMap { $0 }
        let rawSignal = ema(validMACD, period: signalPeriod)
        var signalLine = Array<Double?>(repeating: nil, count: values.count)
        var histogram = Array<Double?>(repeating: nil, count: values.count)
        var idx = 0
        for i in 0..<values.count {
            if let m = macdLine[i] {
                let s = rawSignal[idx]
                signalLine[i] = s
                if let s { histogram[i] = m - s }
                idx += 1
            }
        }
        return (macdLine, signalLine, histogram)
    }

    // MARK: - 7. Bollinger Bands
    static func bollingerBands(_ values: [Double], period: Int = 20, stdDevMultiplier: Double = 2.0)
    -> (upper: [Double?], middle: [Double?], lower: [Double?]) {
        let middle = sma(values, period: period)
        var upper = Array<Double?>(repeating: nil, count: values.count)
        var lower = Array<Double?>(repeating: nil, count: values.count)
        guard values.count >= period else { return (upper, middle, lower) }
        for i in (period - 1)..<values.count {
            guard let mean = middle[i] else { continue }
            var variance = 0.0
            for j in (i - period + 1)...i {
                let diff = values[j] - mean
                variance += diff * diff
            }
            let sd = sqrt(variance / Double(period))
            upper[i] = mean + stdDevMultiplier * sd
            lower[i] = mean - stdDevMultiplier * sd
        }
        return (upper, middle, lower)
    }

    // MARK: - 8. Stochastic Oscillator
    static func stochastic(_ candles: [Candle], kPeriod: Int = 14, dPeriod: Int = 3, smooth: Int = 3)
    -> (k: [Double?], d: [Double?]) {
        var rawK = Array<Double?>(repeating: nil, count: candles.count)
        if candles.count >= kPeriod {
            for i in (kPeriod - 1)..<candles.count {
                let slice = candles[(i - kPeriod + 1)...i]
                let high = slice.map(\.high).max() ?? 0
                let low = slice.map(\.low).min() ?? 0
                let denom = high - low
                rawK[i] = denom > 0 ? ((candles[i].close - low) / denom) * 100.0 : 50.0
            }
        }
        let smoothedK = smaOptional(rawK, period: smooth)
        let dLine = smaOptional(smoothedK, period: dPeriod)
        return (smoothedK, dLine)
    }

    // MARK: - 9. Stochastic RSI
    static func stochasticRSI(_ values: [Double], rsiPeriod: Int = 14, stochPeriod: Int = 14, kSmooth: Int = 3, dSmooth: Int = 3)
    -> (k: [Double?], d: [Double?]) {
        let rsiValues = rsi(values, period: rsiPeriod)
        var rawStoch = Array<Double?>(repeating: nil, count: values.count)
        if values.count >= stochPeriod {
            for i in (stochPeriod - 1)..<values.count {
                let window = rsiValues[(i - stochPeriod + 1)...i].compactMap { $0 }
                guard window.count == stochPeriod, let current = rsiValues[i],
                      let low = window.min(), let high = window.max() else { continue }
                let denom = high - low
                rawStoch[i] = denom > 0 ? ((current - low) / denom) * 100.0 : 50.0
            }
        }
        let kLine = smaOptional(rawStoch, period: kSmooth)
        let dLine = smaOptional(kLine, period: dSmooth)
        return (kLine, dLine)
    }

    // MARK: - 10. ATR (Average True Range)
    static func atr(_ candles: [Candle], period: Int = 14) -> [Double?] {
        guard candles.count > period else {
            return Array(repeating: nil, count: candles.count)
        }
        var tr = Array(repeating: 0.0, count: candles.count)
        tr[0] = candles[0].high - candles[0].low
        for i in 1..<candles.count {
            let hl = candles[i].high - candles[i].low
            let hc = abs(candles[i].high - candles[i - 1].close)
            let lc = abs(candles[i].low - candles[i - 1].close)
            tr[i] = max(hl, max(hc, lc))
        }
        var out = Array<Double?>(repeating: nil, count: candles.count)
        let initial = tr[1...period].reduce(0, +) / Double(period)
        out[period] = initial
        var prev = initial
        for i in (period + 1)..<candles.count {
            let current = ((prev * Double(period - 1)) + tr[i]) / Double(period)
            out[i] = current
            prev = current
        }
        return out
    }

    // MARK: - 11. ADX (Average Directional Index)
    static func adx(_ candles: [Candle], period: Int = 14)
    -> (adx: [Double?], plusDI: [Double?], minusDI: [Double?]) {
        let count = candles.count
        guard count > period * 2 else {
            let empty = Array<Double?>(repeating: nil, count: count)
            return (empty, empty, empty)
        }
        var plusDM = Array(repeating: 0.0, count: count)
        var minusDM = Array(repeating: 0.0, count: count)
        var tr = Array(repeating: 0.0, count: count)

        for i in 1..<count {
            let upMove = candles[i].high - candles[i - 1].high
            let downMove = candles[i - 1].low - candles[i].low
            plusDM[i] = (upMove > downMove && upMove > 0) ? upMove : 0
            minusDM[i] = (downMove > upMove && downMove > 0) ? downMove : 0
            let hl = candles[i].high - candles[i].low
            let hc = abs(candles[i].high - candles[i - 1].close)
            let lc = abs(candles[i].low - candles[i - 1].close)
            tr[i] = max(hl, max(hc, lc))
        }

        var smoothTR = tr[1...period].reduce(0, +)
        var smoothPlusDM = plusDM[1...period].reduce(0, +)
        var smoothMinusDM = minusDM[1...period].reduce(0, +)

        var plusDI = Array<Double?>(repeating: nil, count: count)
        var minusDI = Array<Double?>(repeating: nil, count: count)
        var dx = Array<Double?>(repeating: nil, count: count)

        for i in period..<count {
            if i > period {
                smoothTR = smoothTR - (smoothTR / Double(period)) + tr[i]
                smoothPlusDM = smoothPlusDM - (smoothPlusDM / Double(period)) + plusDM[i]
                smoothMinusDM = smoothMinusDM - (smoothMinusDM / Double(period)) + minusDM[i]
            }
            let pDI = smoothTR > 0 ? 100.0 * (smoothPlusDM / smoothTR) : 0
            let mDI = smoothTR > 0 ? 100.0 * (smoothMinusDM / smoothTR) : 0
            plusDI[i] = pDI
            minusDI[i] = mDI
            let denom = pDI + mDI
            dx[i] = denom > 0 ? 100.0 * abs(pDI - mDI) / denom : 0
        }

        var adxOut = Array<Double?>(repeating: nil, count: count)
        let firstADXIndex = period * 2 - 1
        let initialSlice = dx[period...firstADXIndex].compactMap { $0 }
        guard initialSlice.count == period else { return (adxOut, plusDI, minusDI) }
        var prevADX = initialSlice.reduce(0, +) / Double(period)
        adxOut[firstADXIndex] = prevADX
        for i in (firstADXIndex + 1)..<count {
            guard let currentDX = dx[i] else { continue }
            prevADX = ((prevADX * Double(period - 1)) + currentDX) / Double(period)
            adxOut[i] = prevADX
        }
        return (adxOut, plusDI, minusDI)
    }

    // MARK: - 12. CCI (Commodity Channel Index)
    static func cci(_ candles: [Candle], period: Int = 20) -> [Double?] {
        let typical = candles.map(\.typicalPrice)
        let ma = sma(typical, period: period)
        var out = Array<Double?>(repeating: nil, count: candles.count)
        guard candles.count >= period else { return out }
        for i in (period - 1)..<candles.count {
            guard let mean = ma[i] else { continue }
            var meanDev = 0.0
            for j in (i - period + 1)...i {
                meanDev += abs(typical[j] - mean)
            }
            meanDev /= Double(period)
            out[i] = meanDev > 0 ? (typical[i] - mean) / (0.015 * meanDev) : 0
        }
        return out
    }

    // MARK: - 13. OBV (On-Balance Volume)
    static func obv(_ candles: [Candle]) -> [Double?] {
        guard !candles.isEmpty else { return [] }
        var out = Array<Double?>(repeating: nil, count: candles.count)
        var running = 0.0
        out[0] = 0.0
        for i in 1..<candles.count {
            if candles[i].close > candles[i - 1].close {
                running += candles[i].volume
            } else if candles[i].close < candles[i - 1].close {
                running -= candles[i].volume
            }
            out[i] = running
        }
        return out
    }

    // MARK: - 14. MFI (Money Flow Index)
    static func mfi(_ candles: [Candle], period: Int = 14) -> [Double?] {
        guard candles.count > period else {
            return Array(repeating: nil, count: candles.count)
        }
        var out = Array<Double?>(repeating: nil, count: candles.count)
        var positiveMF = Array(repeating: 0.0, count: candles.count)
        var negativeMF = Array(repeating: 0.0, count: candles.count)
        for i in 1..<candles.count {
            let flow = candles[i].typicalPrice * candles[i].volume
            if candles[i].typicalPrice > candles[i - 1].typicalPrice {
                positiveMF[i] = flow
            } else if candles[i].typicalPrice < candles[i - 1].typicalPrice {
                negativeMF[i] = flow
            }
        }
        for i in period..<candles.count {
            let pos = positiveMF[(i - period + 1)...i].reduce(0, +)
            let neg = negativeMF[(i - period + 1)...i].reduce(0, +)
            out[i] = neg == 0 ? 100.0 : 100.0 - (100.0 / (1.0 + pos / neg))
        }
        return out
    }

    // MARK: - 15. Ichimoku Cloud
    static func ichimoku(_ candles: [Candle], tenkanPeriod: Int = 9, kijunPeriod: Int = 26, senkouBPeriod: Int = 52, displacement: Int = 26)
    -> (tenkan: [Double?], kijun: [Double?], senkouA: [Double?], senkouB: [Double?], chikou: [Double?]) {
        func midpoint(_ index: Int, period: Int) -> Double? {
            guard index >= period - 1 else { return nil }
            let slice = candles[(index - period + 1)...index]
            guard let hi = slice.map(\.high).max(), let lo = slice.map(\.low).min() else { return nil }
            return (hi + lo) / 2.0
        }
        let n = candles.count
        var tenkan = Array<Double?>(repeating: nil, count: n)
        var kijun = Array<Double?>(repeating: nil, count: n)
        var senkouA = Array<Double?>(repeating: nil, count: n)
        var senkouB = Array<Double?>(repeating: nil, count: n)
        var chikou = Array<Double?>(repeating: nil, count: n)

        for i in 0..<n {
            tenkan[i] = midpoint(i, period: tenkanPeriod)
            kijun[i] = midpoint(i, period: kijunPeriod)
            if i + displacement < n {
                if let t = tenkan[i], let k = kijun[i] { senkouA[i+displacement] = (t+k)/2 }
                senkouB[i+displacement] = midpoint(i,period:senkouBPeriod)
            }
            if i >= displacement {
                chikou[i - displacement] = candles[i].close
            }
        }
        return (tenkan, kijun, senkouA, senkouB, chikou)
    }

    // MARK: - 16. VWAP
    static func vwap(_ candles: [Candle]) -> [Double?] {
        guard !candles.isEmpty else { return [] }
        var out = Array<Double?>(repeating: nil, count: candles.count)
        var cumulativePV = 0.0
        var cumulativeVol = 0.0
        var lastDay = History.bucket(candles[0].timestamp,.d1)
        for i in 0..<candles.count {
            let day = History.bucket(candles[i].timestamp,.d1)
            if day != lastDay {
                cumulativePV = 0
                cumulativeVol = 0
                lastDay = day
            }
            cumulativePV += candles[i].typicalPrice * candles[i].volume
            cumulativeVol += candles[i].volume
            out[i] = cumulativeVol > 0 ? cumulativePV / cumulativeVol : nil
        }
        return out
    }

    // MARK: - 17. Parabolic SAR
    static func parabolicSAR(_ candles: [Candle], step: Double = 0.02, maxStep: Double = 0.2) -> [Double?] {
        guard candles.count >= 2 else { return Array(repeating: nil, count: candles.count) }
        var out = Array<Double?>(repeating: nil, count: candles.count)
        var isLong = candles[1].close >= candles[0].close
        var af = step
        var ep = isLong ? max(candles[0].high, candles[1].high) : min(candles[0].low, candles[1].low)
        var sar = isLong ? min(candles[0].low, candles[1].low) : max(candles[0].high, candles[1].high)
        out[1] = sar

        for i in 2..<candles.count {
            var nextSAR = sar + af * (ep - sar)
            if isLong {
                nextSAR = min(nextSAR, candles[i - 1].low, candles[i - 2].low)
                if candles[i].low < nextSAR {
                    isLong = false
                    nextSAR = ep
                    ep = candles[i].low
                    af = step
                } else if candles[i].high > ep {
                    ep = candles[i].high
                    af = min(af + step, maxStep)
                }
            } else {
                nextSAR = max(nextSAR, candles[i - 1].high, candles[i - 2].high)
                if candles[i].high > nextSAR {
                    isLong = true
                    nextSAR = ep
                    ep = candles[i].high
                    af = step
                } else if candles[i].low < ep {
                    ep = candles[i].low
                    af = min(af + step, maxStep)
                }
            }
            sar = nextSAR
            out[i] = sar
        }
        return out
    }

    // MARK: - 18. Supertrend
    static func supertrend(_ candles: [Candle], period: Int = 10, multiplier: Double = 3.0)
    -> (line: [Double?], direction: [Double?]) {
        let atrVals = atr(candles, period: period)
        var line = Array<Double?>(repeating: nil, count: candles.count)
        var direction = Array<Double?>(repeating: nil, count: candles.count)
        var upperBand = 0.0
        var lowerBand = 0.0
        var isBullish = true

        for i in 0..<candles.count {
            guard let a = atrVals[i] else { continue }
            let hl2 = candles[i].hl2
            let basicUpper = hl2 + multiplier * a
            let basicLower = hl2 - multiplier * a

            if i == period {
                upperBand = basicUpper
                lowerBand = basicLower
                isBullish = candles[i].close >= basicLower
            } else {
                upperBand = (basicUpper < upperBand || candles[i - 1].close > upperBand) ? basicUpper : upperBand
                lowerBand = (basicLower > lowerBand || candles[i - 1].close < lowerBand) ? basicLower : lowerBand
                if isBullish && candles[i].close < lowerBand {
                    isBullish = false
                } else if !isBullish && candles[i].close > upperBand {
                    isBullish = true
                }
            }
            line[i] = isBullish ? lowerBand : upperBand
            direction[i] = isBullish ? 1.0 : -1.0
        }
        return (line, direction)
    }

    // MARK: - 19. Fibonacci Retracement Levels
    static func fibonacciLevels(_ candles: [Candle], lookback: Int = 100) -> [HorizontalLevel] {
        let slice = candles.suffix(lookback)
        guard let hi = slice.map(\.high).max(), let lo = slice.map(\.low).min(), hi > lo else {
            return []
        }
        let diff = hi - lo
        let ratios: [(String, Double, String)] = [
            ("0.0%", 0.0, "#94A3B8"),
            ("23.6%", 0.236, "#38BDF8"),
            ("38.2%", 0.382, "#34D399"),
            ("50.0%", 0.500, "#FBBF24"),
            ("61.8%", 0.618, "#FB923C"),
            ("78.6%", 0.786, "#F472B6"),
            ("100.0%", 1.0, "#94A3B8")
        ]
        return ratios.map { label, r, hex in
            HorizontalLevel(label: "Fib \(label)", price: hi - diff * r, colorHex: hex)
        }
    }

    // MARK: - 20. Standard Pivot Points
    static func pivotPoints(_ candles: [Candle]) -> [HorizontalLevel] {
        guard candles.count >= 2 else { return [] }
        let prev = candles[candles.count - 2]
        let p = (prev.high + prev.low + prev.close) / 3.0
        let r1 = 2 * p - prev.low
        let s1 = 2 * p - prev.high
        let r2 = p + (prev.high - prev.low)
        let s2 = p - (prev.high - prev.low)
        let r3 = prev.high + 2 * (p - prev.low)
        let s3 = prev.low - 2 * (prev.high - p)
        return [
            HorizontalLevel(label: "R3", price: r3, colorHex: "#F43F5E"),
            HorizontalLevel(label: "R2", price: r2, colorHex: "#FB7185"),
            HorizontalLevel(label: "R1", price: r1, colorHex: "#FDA4AF"),
            HorizontalLevel(label: "PP", price: p, colorHex: "#FBBF24"),
            HorizontalLevel(label: "S1", price: s1, colorHex: "#6EE7B7"),
            HorizontalLevel(label: "S2", price: s2, colorHex: "#34D399"),
            HorizontalLevel(label: "S3", price: s3, colorHex: "#10B981")
        ]
    }

    // MARK: - 21. Volume Profile (Visible Range)
    static func volumeProfile(_ candles: [Candle], binCount: Int = 24, lookback: Int = 120) -> [VolumeProfileBin] {
        let slice = Array(candles.suffix(lookback))
        guard slice.count >= 10,
              let minPrice = slice.map(\.low).min(),
              let maxPrice = slice.map(\.high).max(),
              maxPrice > minPrice else {
            return []
        }
        let step = (maxPrice - minPrice) / Double(binCount)
        var buys = Array(repeating: 0.0, count: binCount)
        var sells = Array(repeating: 0.0, count: binCount)
        for c in slice {
            let idx = min(binCount - 1, max(0, Int((c.typicalPrice - minPrice) / step)))
            if c.isBullish {
                buys[idx] += c.volume
            } else {
                sells[idx] += c.volume
            }
        }
        return (0..<binCount).map { i in
            let priceLevel = minPrice + (Double(i) + 0.5) * step
            return VolumeProfileBin(priceLevel: priceLevel, buyVolume: buys[i], sellVolume: sells[i])
        }
    }

    // MARK: - Helpers
    private static func smaOptional(_ values: [Double?], period: Int) -> [Double?] {
        var out = Array<Double?>(repeating: nil, count: values.count)
        guard period > 0, values.count >= period else { return out }
        for i in (period - 1)..<values.count {
            let slice = values[(i - period + 1)...i].compactMap { $0 }
            if slice.count == period {
                out[i] = slice.reduce(0, +) / Double(period)
            }
        }
        return out
    }

    static func zipSeries(_ times: [TimeInterval], _ values: [Double?]) -> [IndicatorSeriesPoint] {
        var result: [IndicatorSeriesPoint] = []
        result.reserveCapacity(values.count)
        for i in 0..<min(times.count, values.count) {
            if let v = values[i], v.isFinite {
                result.append(IndicatorSeriesPoint(time: times[i], value: v))
            }
        }
        return result
    }
}
