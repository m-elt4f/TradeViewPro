#if DEBUG && targetEnvironment(simulator)
import SwiftUI
import UIKit

// Sample main-run-loop availability during the UI journey, including system interactions.
struct ChartCadence: UIViewRepresentable {
    static let enabled = ProcessInfo.processInfo.arguments.contains("-profileChart")
    final class Probe: UIView {
        var link: CADisplayLink?
        var previous = 0.0, reported = 0.0, longest = 0.0
        var histogram = [Int](repeating:0,count:501)
        var count = 0, gaps = 0
        override func didMoveToWindow() {
            super.didMoveToWindow()
            link?.invalidate()
            link = nil
            previous = 0
            guard window != nil else { return }
            let timer = CADisplayLink(target:self,selector:#selector(sample(_:)))
            link = timer
            timer.add(to:.main,forMode:.common)
        }
        @objc func sample(_ timer: CADisplayLink) {
            let now = CACurrentMediaTime()
            defer { previous = now }
            guard previous > 0 else { return }
            count += 1
            let gap = now - previous
            histogram[min(500,max(0,Int((gap*1000).rounded())))] += 1
            if gap > 0.050 { gaps += 1 }
            longest = max(longest,gap)
            if now - reported > 0.5 {
                func quantile(_ percent:Int) -> Int {
                    var sum = 0
                    for (ms,n) in histogram.enumerated() {
                        sum += n
                        if sum*100 >= count*percent { return ms }
                    }
                    return 500
                }
                accessibilityValue = "\(count) intervals, \(gaps) over 50 ms, \(Int(longest*1000)) ms longest, median \(quantile(50)) ms, p95 \(quantile(95)) ms, p99 \(quantile(99)) ms"
                reported = now
            }
        }
    }
    func makeUIView(context:Context) -> Probe {
        let view = Probe(frame:.zero)
        view.isAccessibilityElement = true
        view.accessibilityIdentifier = "chart.cadence"
        return view
    }
    func updateUIView(_ uiView:Probe,context:Context) {}
    static func dismantleUIView(_ uiView:Probe,coordinator:()) { uiView.link?.invalidate() }
}
#endif
