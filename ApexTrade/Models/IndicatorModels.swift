import Foundation

enum IndicatorType: String, Codable, CaseIterable, Identifiable, Sendable {
    // Moving Averages & Trend Overlays
    case dema = "DEMA"
    case tema = "TEMA"
    case hma = "HMA"
    case anchored = "Anchored VWAP"
    case keltner = "Keltner channels"
    case donchian = "Donchian channels"
    case williams = "Williams %R"
    case roc = "ROC"
    case momentum = "Momentum"
    case cmf = "Chaikin money flow"
    case ad = "Accumulation / Distribution"
    case volumeOsc = "Volume oscillator"
    case deviation = "Standard deviation"
    case zigzag = "Zig Zag"
    case custom = "Formula"
    case sma = "SMA"
    case ema = "EMA"
    case wma = "WMA"
    case vwma = "VWMA"
    case bollingerBands = "Bollinger Bands"
    case ichimoku = "Ichimoku Cloud"
    case vwap = "VWAP"
    case parabolicSAR = "Parabolic SAR"
    case supertrend = "Supertrend"
    case fibonacci = "Fibonacci Levels"
    case pivotPoints = "Pivot Points"
    case volumeProfile = "Volume Profile"

    // Oscillators & Momentum / Volatility / Volume
    case rsi = "RSI"
    case macd = "MACD"
    case stochastic = "Stochastic"
    case stochRSI = "Stochastic RSI"
    case atr = "ATR"
    case adx = "ADX"
    case cci = "CCI"
    case obv = "OBV"
    case mfi = "MFI"

    var id: String { rawValue }

    var isOverlay: Bool {
        switch self {
        case .dema, .tema, .hma, .anchored, .keltner, .donchian, .zigzag,
             .sma, .ema, .wma, .vwma, .bollingerBands, .ichimoku, .vwap,
             .parabolicSAR, .supertrend, .fibonacci, .pivotPoints, .volumeProfile:
            return true
        default:
            return false
        }
    }

    var shortName: String {
        switch self {
        case .bollingerBands: return "BB"
        case .ichimoku: return "ICHI"
        case .parabolicSAR: return "PSAR"
        case .supertrend: return "ST"
        case .stochastic: return "STOCH"
        case .stochRSI: return "STOCH RSI"
        case .fibonacci: return "FIB"
        case .pivotPoints: return "PIVOT"
        case .volumeProfile: return "VP"
        default: return rawValue
        }
    }

    var defaultColorHex: String {
        switch self {
        case .sma: return "#38BDF8"
        case .ema: return "#F59E0B"
        case .wma: return "#A78BFA"
        case .vwma: return "#2DD4BF"
        case .bollingerBands: return "#60A5FA"
        case .ichimoku: return "#34D399"
        case .vwap: return "#FB923C"
        case .parabolicSAR: return "#F472B6"
        case .supertrend: return "#10B981"
        case .fibonacci: return "#FBBF24"
        case .pivotPoints: return "#94A3B8"
        case .volumeProfile: return "#6366F1"
        case .rsi: return "#C084FC"
        case .macd: return "#38BDF8"
        case .stochastic: return "#F43F5E"
        case .stochRSI: return "#FB7185"
        case .atr: return "#FACC15"
        case .adx: return "#4ADE80"
        case .cci: return "#22D3EE"
        case .obv: return "#818CF8"
        case .mfi: return "#34D399"
        default: return "#2DD4BF"
        }
    }

    var defaultParameters: [String: Double] {
        switch self {
        case .sma, .ema, .wma, .vwma: return ["period": 20]
        case .bollingerBands: return ["period": 20, "stdDev": 2.0]
        case .ichimoku: return ["tenkan": 9, "kijun": 26, "senkouB": 52, "displacement": 26]
        case .vwap: return [:]
        case .parabolicSAR: return ["step": 0.02, "maxStep": 0.2]
        case .supertrend: return ["period": 10, "multiplier": 3.0]
        case .fibonacci: return ["lookback": 100]
        case .pivotPoints: return [:]
        case .volumeProfile: return ["bins": 24, "lookback": 120]
        case .rsi: return ["period": 14]
        case .macd: return ["fast": 12, "slow": 26, "signal": 9]
        case .stochastic: return ["kPeriod": 14, "dPeriod": 3, "smooth": 3]
        case .stochRSI: return ["rsiPeriod": 14, "stochPeriod": 14, "kSmooth": 3, "dSmooth": 3]
        case .atr: return ["period": 14]
        case .adx: return ["period": 14]
        case .cci: return ["period": 20]
        case .obv: return [:]
        case .anchored: return ["lookback":100]
        case .keltner: return ["period":20,"multiplier":2]
        case .zigzag: return ["percent":3]
        case .custom, .ad: return [:]
        default: return ["period":14]
        }
    }
}

struct IndicatorConfig: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var type: IndicatorType
    var isEnabled: Bool = true
    var colorHex: String
    var secondaryColorHex: String
    var lineWidth: Double = 1.8
    var formula: String?
    var script: String?
    var scriptName: String?
    var overlay: Bool?
    var parameters: [String: Double]

    init(type: IndicatorType, isEnabled: Bool = true) {
        self.type = type
        self.isEnabled = isEnabled
        self.colorHex = type.defaultColorHex
        self.secondaryColorHex = "#F43F5E"
        self.parameters = type.defaultParameters
    }

    var displayLabel: String {
        if let scriptName { return scriptName }
        if let p = parameters["period"] {
            return "\(type.shortName) \(Int(p))"
        }
        if type == .macd,
           let f = parameters["fast"], let s = parameters["slow"], let sig = parameters["signal"] {
            return "MACD \(Int(f)),\(Int(s)),\(Int(sig))"
        }
        return type.shortName
    }
}

struct IndicatorTemplate: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var name: String
    var indicators: [IndicatorConfig]
    var createdAt: Date = Date()
}

struct IndicatorSeriesPoint: Codable, Sendable {
    let time: TimeInterval
    let value: Double
}

struct RSICloseState:Codable,Sendable {
    let period:Int
    let gain,loss,close:Double
    func revising(_ value:Double) -> Double {
        let delta = value-close
        let g = (gain*Double(period-1)+max(delta,0))/Double(period)
        let l = (loss*Double(period-1)+max(-delta,0))/Double(period)
        return l == 0 ? 100:100-100/(1+g/l)
    }
}

struct IndicatorOutput: Codable, Sendable {
    var closedRSI:RSICloseState?
    let configID: UUID
    let type: IndicatorType
    let label: String
    let isOverlay: Bool
    let colorHex: String
    let secondaryColorHex: String
    let lineWidth: Double
    /// Named series for multi-line indicators (e.g. "upper", "middle", "lower", "macd", "signal", "histogram")
    let series: [String: [IndicatorSeriesPoint]]
    /// Horizontal reference levels (e.g. Pivot Points, Fibonacci levels)
    let horizontalLevels: [HorizontalLevel]
    /// Optional volume profile buckets
    let volumeBins: [VolumeProfileBin]

    init(
        config: IndicatorConfig,
        series: [String: [IndicatorSeriesPoint]] = [:],
        horizontalLevels: [HorizontalLevel] = [],
        volumeBins: [VolumeProfileBin] = []
    ) {
        self.configID = config.id
        self.type = config.type
        self.label = config.displayLabel
        self.isOverlay = config.overlay ?? config.type.isOverlay
        self.colorHex = config.colorHex
        self.secondaryColorHex = config.secondaryColorHex
        self.lineWidth = config.lineWidth
        self.series = series
        self.horizontalLevels = horizontalLevels
        self.volumeBins = volumeBins
    }
}

struct HorizontalLevel: Codable, Sendable, Identifiable {
    var id: String { "\(label)-\(price)" }
    let label: String
    let price: Double
    let colorHex: String
}

struct VolumeProfileBin: Codable, Sendable, Identifiable {
    var id: Double { priceLevel }
    let priceLevel: Double
    let buyVolume: Double
    let sellVolume: Double
    var totalVolume: Double { buyVolume + sellVolume }
}

// MARK: - Technical Analysis Summary

enum SignalRating: String, Codable, Sendable {
    case strongBuy = "Strong Buy"
    case buy = "Buy"
    case neutral = "Neutral"
    case sell = "Sell"
    case strongSell = "Strong Sell"

    var score: Int {
        switch self {
        case .strongBuy: return 2
        case .buy: return 1
        case .neutral: return 0
        case .sell: return -1
        case .strongSell: return -2
        }
    }
}

struct TechnicalSignalItem: Identifiable, Codable, Sendable {
    var id: String { name }
    let name: String
    let category: String
    let valueText: String
    let action: SignalRating
}

struct TechnicalAnalysisSummary: Codable, Sendable {
    let symbolID: String
    let timeframe: Timeframe
    let computedAt: Date
    let overallRating: SignalRating
    let buyCount: Int
    let neutralCount: Int
    let sellCount: Int
    let movingAverageRating: SignalRating
    let oscillatorRating: SignalRating
    let signals: [TechnicalSignalItem]
}
