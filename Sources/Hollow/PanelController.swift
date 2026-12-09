import AppKit
import QuartzCore

final class PanelController {
    let panel = NotchPanel()
    let browser = BrowserView(frame: .zero)
    private var expanded = false
    private var isClosing = false
    private var pinned = false
    private var hideWork: DispatchWorkItem?
    private var closeGeneration: UInt = 0
    var settingsVisibilityHandler: (() -> Bool)?
    private var settingsWindowVisible: Bool { settingsVisibilityHandler?() == true }

    init() {
        panel.contentView = browser
        browser.autoresizingMask = [.width, .height]
        browser.frame = CGRect(x: 0, y: 0, width: 680, height: 440)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged(_:)), name: .hollowSettingsChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(closePanel), name: .hollowEscape, object: nil)
        applyAppearance()
    }
    func toggle() { if expanded { close() } else { open() } }
    func open() {
        guard !settingsWindowVisible, let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        hideWork?.cancel()
        closeGeneration &+= 1
        isClosing = false
        pinned = false
        let notch = NotchGeometry.rect(on: screen)
        let width = min(screen.frame.width * 0.96, max(420, CGFloat(Settings.shared.panelWidth)))
        let height = min(screen.frame.height * 0.96, max(260, CGFloat(Settings.shared.panelHeight)))
        let target = CGRect(x: notch.midX - width / 2, y: screen.frame.maxY - height, width: width, height: height)
        let from = panel.isVisible ? panel.frame : notch
        panel.contentView = browser
        panel.ignoresMouseEvents = false
        panel.alphaValue = 1
        panel.setFrame(from, display: false)
        panel.orderFrontRegardless()
        expanded = true
        applyAppearance()
        browser.alphaValue = 0.01
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKey()
        if browser.webView.url == nil || browser.webView.url?.absoluteString == "about:blank" { browser.loadHome() }
        browser.needsLayout = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.36
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1.0)
            panel.animator().setFrame(target, display: true)
            browser.animator().alphaValue = 1
        }
    }
    func close(completion: (() -> Void)? = nil) {
        guard expanded else { completion?(); return }
        hideWork?.cancel()
        pinned = false
        closeGeneration &+= 1
        let generation = closeGeneration
        expanded = false
        isClosing = true
        guard let screen = panel.screen ?? NSScreen.main ?? NSScreen.screens.first else {
            panel.orderOut(nil)
            panel.ignoresMouseEvents = true
            isClosing = false
            completion?()
            return
        }
        let notch = NotchGeometry.rect(on: screen)
        var completed = false
        let finish: () -> Void = { [weak self] in
            guard let self, !completed else { return }
            completed = true
            guard generation == self.closeGeneration else { completion?(); return }
            guard !self.expanded else { completion?(); return }
            self.isClosing = false
            self.panel.orderOut(nil)
            self.panel.ignoresMouseEvents = true
            self.panel.alphaValue = 0
            self.browser.alphaValue = 1
            completion?()
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.28
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.55, 0.0, 0.8, 0.15)
            panel.animator().setFrame(notch, display: true)
            browser.animator().alphaValue = 0.01
        }, completionHandler: finish)
        // Keep the panel state recoverable if AppKit drops the animation completion.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { finish() }
    }
    func hover(_ point: NSPoint) {
        guard Settings.shared.hoverEnabled, !expanded, !isClosing, !settingsWindowVisible, !browser.isInElementFullscreen else { return }
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        if NotchGeometry.rect(on: screen).insetBy(dx: -Settings.shared.tolerance, dy: -Settings.shared.tolerance).contains(point) {
            DispatchQueue.main.asyncAfter(deadline: .now() + Settings.shared.hoverDelay) { [weak self] in
                guard let self, !self.expanded, !self.isClosing, !self.settingsWindowVisible, let s = NSScreen.main ?? NSScreen.screens.first,
                      NotchGeometry.rect(on: s).insetBy(dx: -Settings.shared.tolerance, dy: -Settings.shared.tolerance).contains(NSEvent.mouseLocation) else { return }
                self.open()
            }
        }
    }
    func pointerMoved(_ point: NSPoint) {
        guard expanded, !settingsWindowVisible, Settings.shared.hideOnMouseExit, !browser.isInElementFullscreen,
              !panel.frame.contains(point) else { return }
        browser.pointerMovedOutsidePanel()
    }
    func pin() { pinned = true }
    @objc private func closePanel() { close() }
    @objc private func settingsChanged(_ notification: Notification) {
        applyAppearance()
        guard expanded, let screen = panel.screen ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let notch = NotchGeometry.rect(on: screen)
        let width = min(screen.frame.width * 0.96, max(420, CGFloat(Settings.shared.panelWidth)))
        let height = min(screen.frame.height * 0.96, max(260, CGFloat(Settings.shared.panelHeight)))
        let target = CGRect(x: notch.midX - width / 2, y: screen.frame.maxY - height, width: width, height: height)
        panel.setFrame(target, display: true)
        browser.needsLayout = true
    }
    private func applyAppearance() {
        let color = Self.color(from: Settings.shared.backgroundColor)
        panel.backgroundColor = .clear
        panel.alphaValue = expanded ? CGFloat(Settings.shared.opacity) : 0
        browser.layer?.backgroundColor = color.cgColor
        browser.layer?.cornerRadius = CGFloat(Settings.shared.cornerRadius)
        browser.layer?.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        browser.layer?.setNeedsDisplay()
        panel.updateShape()
    }
    private static func color(from hex: String) -> NSColor {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let number = UInt32(value, radix: 16) else { return .black }
        return NSColor(calibratedRed: CGFloat((number >> 16) & 255) / 255, green: CGFloat((number >> 8) & 255) / 255, blue: CGFloat(number & 255) / 255, alpha: 1)
    }
}
extension Notification.Name { static let hollowEscape = Notification.Name("HollowEscape") }
