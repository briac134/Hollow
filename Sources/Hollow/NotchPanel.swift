import AppKit
import QuartzCore

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            if let browser = contentView as? BrowserView, browser.isInElementFullscreen { browser.exitElementFullscreen() }
            else { NotificationCenter.default.post(name: .hollowEscape, object: nil) }
        } else { super.keyDown(with: event) }
    }
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .statusBar + 1
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        hidesOnDeactivate = false
        ignoresMouseEvents = true
    }
    func updateShape() {
        guard let content = contentView, content.bounds.width > 0, content.bounds.height > 0 else { return }
        content.wantsLayer = true
        guard let layer = content.layer else { return }
        let w = content.bounds.width
        let h = content.bounds.height
        let shoulder: CGFloat = min(34, w / 5)
        let drop: CGFloat = min(14, h / 12)
        let radius: CGFloat = min(24, h / 8)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: h - drop))
        path.addCurve(to: CGPoint(x: shoulder, y: h), control1: CGPoint(x: shoulder * 0.65, y: h - drop), control2: CGPoint(x: shoulder * 0.55, y: h))
        path.addLine(to: CGPoint(x: w - shoulder, y: h))
        path.addCurve(to: CGPoint(x: w, y: h - drop), control1: CGPoint(x: w - shoulder * 0.55, y: h), control2: CGPoint(x: w - shoulder * 0.65, y: h - drop))
        path.addLine(to: CGPoint(x: w, y: radius))
        path.addQuadCurve(to: CGPoint(x: w - radius, y: 0), control: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: radius, y: 0))
        path.addQuadCurve(to: CGPoint(x: 0, y: radius), control: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: 0, y: h - drop))
        path.closeSubpath()
        let mask = CAShapeLayer()
        mask.frame = content.bounds
        mask.path = path
        layer.mask = mask
        layer.masksToBounds = true
        layer.cornerRadius = 0
    }
}
