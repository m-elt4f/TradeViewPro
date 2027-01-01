import SwiftUI
import UIKit

enum ChartInput {
    case start(CGPoint), move(CGPoint), finish(CGPoint), cancel, tap(CGPoint), reset
    case inspect(CGPoint), zoom(CGPoint,CGFloat), coast(CGFloat)
}

struct ChartTouch: UIViewRepresentable {
    var send: (ChartInput) -> Bool
    func makeUIView(context: Context) -> Surface { Surface() }
    func updateUIView(_ ui: Surface, context: Context) { ui.send = send }
    static func dismantleUIView(_ ui: Surface, coordinator: ()) { ui.stop(); ui.send = nil }

    final class Surface: UIView, UIGestureRecognizerDelegate {
        var send: ((ChartInput) -> Bool)?
        private var link: CADisplayLink?
        private var velocity: CGFloat = 0
        private var previous: CFTimeInterval = 0
        private var canCoast = false
        private var pinching = false
        init() {
            super.init(frame:.zero)
            isMultipleTouchEnabled = true
            let pan = UIPanGestureRecognizer(target:self,action:#selector(drag(_:)))
            pan.maximumNumberOfTouches = 1
            let press = UILongPressGestureRecognizer(target:self,action:#selector(hold(_:)))
            press.minimumPressDuration = 0.32
            press.allowableMovement = 9
            let tap = UITapGestureRecognizer(target:self,action:#selector(hit(_:)))
            let twice = UITapGestureRecognizer(target:self,action:#selector(reset(_:)))
            twice.numberOfTapsRequired = 2
            tap.require(toFail:twice)
            let pinch = UIPinchGestureRecognizer(target:self,action:#selector(scale(_:)))
            for gesture in [pan,press,tap,twice,pinch] as [UIGestureRecognizer] {
                gesture.delegate = self
                addGestureRecognizer(gesture)
            }
        }
        required init?(coder: NSCoder) { nil }
        override func didMoveToWindow() { super.didMoveToWindow(); if window == nil { stop() } }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            stop()
            return true
        }
        func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool {
            (a is UIPinchGestureRecognizer && b is UIPanGestureRecognizer) ||
            (b is UIPinchGestureRecognizer && a is UIPanGestureRecognizer)
        }
        @objc private func hit(_ g: UITapGestureRecognizer) { _ = send?(.tap(g.location(in:self))) }
        @objc private func reset(_ g: UITapGestureRecognizer) { _ = send?(.reset) }
        @objc private func hold(_ g: UILongPressGestureRecognizer) {
            if g.state == .began || g.state == .changed { _ = send?(.inspect(g.location(in:self))) }
        }
        @objc private func scale(_ g: UIPinchGestureRecognizer) {
            let p = g.location(in:self)
            switch g.state {
            case .began:
                pinching = true
                _ = send?(.cancel)
                _ = send?(.zoom(p,1))
            case .changed: _ = send?(.zoom(p,g.scale))
            default: pinching = false; _ = send?(.cancel)
            }
        }
        @objc private func drag(_ g: UIPanGestureRecognizer) {
            guard !pinching else { return }
            let p = g.location(in:self)
            switch g.state {
            case .began:
                let d = g.translation(in:self)
                canCoast = send?(.start(CGPoint(x:p.x-d.x,y:p.y-d.y))) == true
                _ = send?(.move(p))
            case .changed: _ = send?(.move(p))
            case .ended:
                _ = send?(.finish(p))
                velocity = g.velocity(in:self).x
                guard canCoast, abs(velocity) > 100 else { return }
                previous = CACurrentMediaTime()
                let timer = CADisplayLink(target:self,selector:#selector(step(_:)))
                timer.preferredFrameRateRange = CAFrameRateRange(minimum:30,maximum:120,preferred:120)
                link = timer
                timer.add(to:.main,forMode:.common)
            default: _ = send?(.cancel)
            }
        }
        @objc private func step(_ timer: CADisplayLink) {
            let dt = min(0.05,max(0,timer.targetTimestamp-previous))
            previous = timer.targetTimestamp
            let delta = velocity * dt
            velocity *= exp(-5.5*dt)
            if abs(velocity) < 8 || send?(.coast(delta)) != true { stop() }
        }
        func stop() { link?.invalidate(); link = nil }
    }
}
