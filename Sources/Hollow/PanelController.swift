import AppKit

final class PanelController {
    let panel = NotchPanel()
    let browser = BrowserView(frame: .zero)
    private var expanded = false
    private var pinned = false
    private var idleView = NSView()
    init() {
        panel.contentView = browser
        browser.frame = CGRect(x: 0, y: 0, width: 680, height: 440)
        idleView.wantsLayer = true; idleView.layer?.backgroundColor = NSColor.black.cgColor; idleView.layer?.cornerRadius = 10
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged), name: .hollowSettingsChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(closePanel), name: .hollowEscape, object: nil)
        placeIdleBar()
    }
    func toggle() { if expanded { close() } else { open() } }
    func open() {
        guard let screen = NSScreen.screens.first else { return }
        expanded = true; pinned = false
        let notch = NotchGeometry.rect(on: screen)
        let width = CGFloat(Settings.shared.panelWidth), height = CGFloat(Settings.shared.panelHeight)
        let target = CGRect(x: notch.midX-width/2, y: screen.frame.maxY-height, width: width, height: height)
        panel.contentView = browser
        panel.setFrame(target, display: true, animate: true); panel.orderFrontRegardless(); NSApp.activate(ignoringOtherApps: true); panel.makeKey()
        browser.needsLayout = true
        if browser.webView.url == nil { browser.loadHome() }
    }
    func close() { expanded = false; pinned = false; panel.orderOut(nil); placeIdleBar() }
    func hover(_ point: NSPoint) {
        guard Settings.shared.hoverEnabled, !expanded else { return }
        guard let screen = NSScreen.screens.first else { return }
        if NotchGeometry.rect(on: screen).insetBy(dx: -Settings.shared.tolerance, dy: -Settings.shared.tolerance).contains(point) {
            DispatchQueue.main.asyncAfter(deadline: .now() + Settings.shared.hoverDelay) { [weak self] in
                guard let self, let s = NSScreen.screens.first, NotchGeometry.rect(on: s).insetBy(dx: -Settings.shared.tolerance, dy: -Settings.shared.tolerance).contains(NSEvent.mouseLocation) else { return }; self.open()
            }
        }
    }
    func pin() { pinned = true }
    @objc private func closePanel() { close() }
    @objc private func settingsChanged() { placeIdleBar(); if expanded { open() } }
    private func placeIdleBar() {
        guard !expanded, Settings.shared.idleBar, let screen = NSScreen.screens.first else { idleView.removeFromSuperview(); return }
        let r = NotchGeometry.rect(on: screen)
        idleView.frame = CGRect(x: r.minX, y: r.maxY-8, width: r.width, height: 8)
        if panel.contentView !== idleView { panel.contentView = idleView }
        panel.setFrame(idleView.frame, display: true); panel.orderFrontRegardless()
    }
}
extension Notification.Name { static let hollowEscape = Notification.Name("HollowEscape") }
