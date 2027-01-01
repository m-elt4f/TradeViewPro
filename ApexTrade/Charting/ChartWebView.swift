import SwiftUI
import WebKit

/// SwiftUI wrapper around the local chart.html interactive Canvas charting engine.
struct ChartWebView: UIViewRepresentable {
    let candles: [Candle]
    let indicators: [IndicatorOutput]
    let chartType: ChartType
    let precision: Int
    let livePriceTick: (price: Double, time: Date)?
    let isDarkMode: Bool
    var onRangeChanged: ((Int, Double) -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "rangeChanged")
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.navigationDelegate = context.coordinator

        if let htmlURL = Bundle.main.url(forResource: "chart", withExtension: "html") {
            webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self
        guard context.coordinator.isReady else { return }

        let payload = ChartPayload(
            candles: transformedCandles().map {
                CandleDTO(
                    time: $0.timestamp.timeIntervalSince1970,
                    open: $0.open,
                    high: $0.high,
                    low: $0.low,
                    close: $0.close,
                    volume: $0.volume
                )
            },
            indicators: indicators,
            chartType: chartType.rawValue,
            precision: precision,
            dark: isDarkMode
        )

        let encoder = JSONEncoder()
        if let data = try? encoder.encode(payload),
           let json = String(data: data, encoding: .utf8) {
            let signature = "\(candles.count)-\(candles.last?.close ?? 0)-\(chartType.rawValue)-\(indicators.count)-\(isDarkMode)"
            if context.coordinator.lastPayloadSignature != signature {
                context.coordinator.lastPayloadSignature = signature
                webView.evaluateJavaScript("window.ApexChart && window.ApexChart.setData(\(json));")
            }
        }

        if let tick = livePriceTick, context.coordinator.lastTickPrice != tick.price {
            context.coordinator.lastTickPrice = tick.price
            webView.evaluateJavaScript("window.ApexChart && window.ApexChart.updateLastPrice(\(tick.price), \(tick.time.timeIntervalSince1970));")
        }
    }

    private func transformedCandles() -> [Candle] {
        switch chartType {
        case .heikinAshi:
            return ChartTransformations.heikinAshi(candles)
        case .renko:
            return ChartTransformations.renko(candles)
        default:
            return candles
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: ChartWebView
        var isReady = false
        var lastPayloadSignature: String = ""
        var lastTickPrice: Double = 0

        init(_ parent: ChartWebView) {
            self.parent = parent
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isReady = true
            parent.updateUIView(webView, context: .init(coordinator: self))
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "rangeChanged",
                  let dict = message.body as? [String: Any],
                  let endIdx = dict["endIndex"] as? Int,
                  let visCount = dict["visibleCount"] as? Double else { return }
            parent.onRangeChanged?(endIdx, visCount)
        }
    }

    private struct CandleDTO: Encodable {
        let time: TimeInterval
        let open: Double
        let high: Double
        let low: Double
        let close: Double
        let volume: Double
    }

    private struct ChartPayload: Encodable {
        let candles: [CandleDTO]
        let indicators: [IndicatorOutput]
        let chartType: String
        let precision: Int
        let dark: Bool
    }
}
