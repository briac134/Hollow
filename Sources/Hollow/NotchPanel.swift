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
        hasShadow = false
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
        let topRadius: CGFloat = 8
        let bottomRadius = min(CGFloat(Settings.shared.cornerRadius), min(w / 4, h / 4))
        let screen = self.screen ?? NSScreen.main
        let notch = screen.map { NotchGeometry.rect(on: $0) }
        let notchHeight = min(max(notch?.height ?? 32, 32), h / 2)
        let notchWidth = min(max(120, notch?.width ?? 216), w - 2 * topRadius)
        let leftNotchEdge = (w - notchWidth) / 2
        let rightNotchEdge = leftNotchEdge + notchWidth
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: bottomRadius))
        path.addQuadCurve(to: CGPoint(x: bottomRadius, y: 0), control: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: w - bottomRadius, y: 0))
        path.addQuadCurve(to: CGPoint(x: w, y: bottomRadius), control: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w, y: h - notchHeight))
        path.addCurve(to: CGPoint(x: rightNotchEdge, y: h), control1: CGPoint(x: w, y: h - notchHeight + topRadius), control2: CGPoint(x: rightNotchEdge + topRadius, y: h))
        path.addLine(to: CGPoint(x: leftNotchEdge, y: h))
        path.addCurve(to: CGPoint(x: 0, y: h - notchHeight), control1: CGPoint(x: leftNotchEdge - topRadius, y: h), control2: CGPoint(x: 0, y: h - notchHeight + topRadius))
        path.addLine(to: CGPoint(x: 0, y: bottomRadius))
        path.closeSubpath()
        let mask = CAShapeLayer()
        mask.frame = content.bounds
        mask.path = path
        layer.mask = mask
        layer.masksToBounds = true
        layer.cornerRadius = 0
    }
}
