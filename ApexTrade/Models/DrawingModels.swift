import Foundation
import CoreGraphics

enum DrawingToolType: String, Codable, CaseIterable, Identifiable, Sendable {
    case extended = "Extended line"
    case fibChannel = "Fib channel"
    case fibTime = "Fib time zones"
    case freehand = "Freehand"
    case brush = "Brush"
    case highlight = "Highlighter"
    case trendLine = "Trend Line"
    case horizontalLine = "Horizontal Line"
    case verticalLine = "Vertical Line"
    case ray = "Ray"
    case parallelChannel = "Channel"
    case fibRetracement = "Fib Retracement"
    case fibExtension = "Fib Extension"
    case rectangle = "Rectangle"
    case supportResistanceZone = "S/R Zone"
    case longPosition = "Long Position"
    case shortPosition = "Short Position"
    case textAnnotation = "Text"
    case arrow = "Arrow"
    case positionForecast = "Position Forecast"
    case barsPattern = "Bars Pattern"
    case ghostFeed = "Ghost Feed"
    case sector = "Sector"
    case anchoredVWAP = "Anchored VWAP"
    case fixedProfile = "Fixed Range Volume Profile"
    case anchoredProfile = "Anchored Volume Profile"
    case dateRange = "Date Range"
    case datePrice = "Date and Price Range"
    case priceRange = "Price Range"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .extended, .fibTime, .fibChannel: return "line.diagonal"
        case .freehand, .brush, .highlight: return "paintbrush"
        case .trendLine: return "line.diagonal"
        case .horizontalLine: return "minus"
        case .verticalLine: return "poweron"
        case .ray: return "arrow.up.right"
        case .parallelChannel: return "equal"
        case .fibRetracement: return "list.dash"
        case .fibExtension: return "arrow.up.and.line.horizontal.and.arrow.down"
        case .rectangle: return "rectangle"
        case .supportResistanceZone: return "rectangle.fill"
        case .longPosition: return "arrow.up.square.fill"
        case .shortPosition: return "arrow.down.square.fill"
        case .textAnnotation: return "textformat"
        case .arrow: return "arrow.right"
        case .positionForecast: return "arrow.up.forward.circle"
        case .barsPattern: return "chart.bar.xaxis"
        case .ghostFeed: return "square.on.square.dashed"
        case .sector: return "chart.pie"
        case .anchoredVWAP: return "waveform.path.ecg"
        case .fixedProfile: return "chart.bar.xaxis"
        case .anchoredProfile: return "chart.bar.fill"
        case .dateRange: return "calendar"
        case .datePrice: return "arrow.up.left.and.down.right"
        case .priceRange: return "ruler"
        }
    }

    var requiredAnchorCount: Int {
        switch self {
        case .anchoredVWAP, .anchoredProfile, .horizontalLine, .verticalLine, .textAnnotation:
            return 1
        case .barsPattern, .ghostFeed, .sector, .fibExtension, .parallelChannel, .fibChannel, .longPosition, .shortPosition:
            return 3
        default:
            return 2
        }
    }
}

/// Normalized anchor coordinates relative to visible chart bounds (x: 0..1 time fraction, y: 0..1 price fraction)
/// plus exact price/time anchors for persistence across pan/zoom.
struct DrawingAnchor: Codable, Hashable, Sendable {
    var time: TimeInterval
    var price: Double
    /// Normalized fallback position [0,1] for fast interactive rendering when chart range updates
    var normalizedX: Double
    var normalizedY: Double
}

enum InkStyle: String, Codable, CaseIterable, Sendable {
    case solid, dashed, dotted
    var dash: [CGFloat] {
        switch self { case .solid: return []; case .dashed: return [7,5]; case .dotted: return [1,4] }
    }
}

struct DrawingObject: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var symbolID: String
    var type: DrawingToolType
    var anchors: [DrawingAnchor]
    var colorHex: String = "#38BDF8"
    var lineWidth: Double = 1.8
    var opacity: Double = 0.9
    var text: String = ""
    var hidden: Bool? = false
    var isLocked: Bool = false
    var isSelected: Bool = false
    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    /// Used for Long/Short position tools
    var inkStyle: InkStyle?
    var targetPrice: Double?
    var stopLossPrice: Double?
    // Optional metadata preserves the exact anchors of drawings saved before build 10.
    var candleInterval: Timeframe?
    var lockedRewardPerRisk: Double?
    var keepTarget: Bool?
}

enum MultiChartLayoutMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case single = "1 Chart"
    case splitVertical = "2 Vertical"
    case splitHorizontal = "2 Horizontal"
    case nine = "9 Grid"
    case sixteen = "16 Grid"
    case quad = "4 Grid"

    var id: String { rawValue }

    var paneCount: Int {
        switch self {
        case .single: return 1
        case .splitVertical, .splitHorizontal: return 2
        case .nine: return 9
        case .sixteen: return 16
        case .quad: return 4
        }
    }
}

struct ChartPaneConfig: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var symbolID: String
    var timeframe: Timeframe
    var chartType: ChartType
    var indicators: [IndicatorConfig]
}

struct SavedChartLayout: Identifiable, Codable, Hashable, Sendable {
    var id: UUID = UUID()
    var name: String
    var layoutMode: MultiChartLayoutMode
    var isSynchronized: Bool
    var panes: [ChartPaneConfig]
    var savedAt: Date = Date()
}
