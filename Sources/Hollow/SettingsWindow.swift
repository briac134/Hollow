import AppKit
import WebKit

private final class FlippedDocumentView: NSView {
    override var isFlipped: Bool { true }
}

final class SettingsWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var controls: [String: NSControl] = [:]
    var isVisible: Bool { window?.isVisible == true }
    var onClose: (() -> Void)?

    func show() {
        if let window {
            if window.isMiniaturized { window.deminiaturize(nil) }
            NSApp.activate(ignoringOtherApps: true)
            window.level = .statusBar + 2
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
            return
        }
        let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 520, height: 600), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        w.title = "Hollow Settings"
        w.level = .statusBar + 2
        w.minSize = CGSize(width: 520, height: 420)
        let targetScreen = NSScreen.main ?? NSScreen.screens.first
        if let targetScreen {
            w.setFrameOrigin(NSPoint(x: targetScreen.visibleFrame.midX - w.frame.width / 2, y: targetScreen.visibleFrame.midY - w.frame.height / 2))
        } else { w.center() }
        w.isReleasedWhenClosed = false
        w.delegate = self
        controls.removeAll()
        let root = NSStackView()
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 14
        root.edgeInsets = NSEdgeInsets(top: 24, left: 0, bottom: 28, right: 0)
        root.translatesAutoresizingMaskIntoConstraints = false
        let heading = NSTextField(labelWithString: "Settings")
        heading.font = .systemFont(ofSize: 24, weight: .semibold)
        root.addArrangedSubview(heading)
        addSection("General", to: root)
        addToggle("Show Dock icon", key: "dock", value: Settings.shared.showDockIcon, to: root)
        addToggle("Show menu bar icon", key: "menuBar", value: Settings.shared.showMenuBarIcon, to: root)
        addToggle("Launch at login (macOS 13+)", key: "launch", value: Settings.shared.launchAtLogin, to: root)
        addSection("Appearance", to: root)
        addSlider("Panel width", key: "width", value: Settings.shared.panelWidth, min: 420, max: (NSScreen.main?.frame.width ?? 1200) * 0.96, to: root)
        addSlider("Panel height", key: "height", value: Settings.shared.panelHeight, min: 260, max: (NSScreen.main?.frame.height ?? 900) * 0.96, to: root)
        addSlider("Bottom corner radius", key: "radius", value: Settings.shared.cornerRadius, min: 8, max: 40, to: root)
        addSlider("Panel opacity", key: "opacity", value: Settings.shared.opacity, min: 0.35, max: 1, to: root)
        let color = addText("Background color (hex)", key: "color", value: Settings.shared.backgroundColor, placeholder: "#000000", to: root)
        color.target = self; color.action = #selector(textChanged(_:))
        addSection("Behavior", to: root)
        addToggle("Open on hover", key: "hover", value: Settings.shared.hoverEnabled, to: root)
        addSlider("Hover delay (seconds)", key: "hoverDelay", value: Settings.shared.hoverDelay, min: 0, max: 1, to: root)
        addSlider("Hide delay (seconds)", key: "hideDelay", value: Settings.shared.hideDelay, min: 0, max: 5, to: root)
        addToggle("Hide when pointer leaves panel", key: "mouseExit", value: Settings.shared.hideOnMouseExit, to: root)
        addToggle("Enable ⌥ Space shortcut", key: "hotkey", value: Settings.shared.hotkeyEnabled, to: root)
        addSection("Browser", to: root)
        let engine = NSPopUpButton()
        engine.addItems(withTitles: ["Google", "DuckDuckGo", "Bing", "Custom"])
        engine.selectItem(withTitle: Settings.shared.searchEngine)
        engine.target = self; engine.action = #selector(engineChanged(_:)); engine.widthAnchor.constraint(equalToConstant: 220).isActive = true
        addLabeled("Search engine", control: engine, to: root)
        let custom = addText("Custom search URL (%@ query)", key: "customSearch", value: Settings.shared.customSearchURL, placeholder: "https://example.com/?q=%@", to: root)
        custom.target = self; custom.action = #selector(textChanged(_:))
        let home = addText("Home page", key: "home", value: Settings.shared.homePage, placeholder: "about:blank or https://…", to: root)
        home.target = self; home.action = #selector(textChanged(_:))
        addToggle("Enable tabs", key: "tabs", value: Settings.shared.tabsEnabled, to: root)
        addToggle("Persist cookies and site data", key: "cookies", value: Settings.shared.persistCookies, to: root)
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        let document = FlippedDocumentView()
        document.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(root)
        scroll.documentView = document
        scroll.translatesAutoresizingMaskIntoConstraints = false
        w.contentView = scroll
        NSLayoutConstraint.activate([
            document.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            document.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor),
            document.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            root.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 28),
            root.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -28),
            root.topAnchor.constraint(equalTo: document.topAnchor, constant: 24),
            root.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -28),
            root.widthAnchor.constraint(equalTo: document.widthAnchor, constant: -56)
        ])
        window = w
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
        w.orderFrontRegardless()
    }

    private func addSection(_ title: String, to stack: NSStackView) {
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: 15, weight: .semibold)
        label.textColor = .secondaryLabelColor
        stack.addArrangedSubview(label)
    }
    private func addToggle(_ title: String, key: String, value: Bool, to stack: NSStackView) {
        let b = NSButton(checkboxWithTitle: title, target: self, action: #selector(toggleChanged(_:)))
        b.identifier = NSUserInterfaceItemIdentifier(key)
        b.state = value ? .on : .off
        stack.addArrangedSubview(b)
        controls[key] = b
    }
    private func addSlider(_ title: String, key: String, value: Double, min: Double, max: Double, to stack: NSStackView) {
        let label = NSTextField(labelWithString: "\(title) · \(String(format: "%.2g", value))")
        let slider = NSSlider(value: value, minValue: min, maxValue: max, target: self, action: #selector(sliderChanged(_:)))
        slider.identifier = NSUserInterfaceItemIdentifier(key)
        slider.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -56).isActive = true
        stack.addArrangedSubview(label)
        stack.addArrangedSubview(slider)
        controls[key] = slider
        controls["label_\(key)"] = label
    }
    @discardableResult private func addText(_ title: String, key: String, value: String, placeholder: String, to stack: NSStackView) -> NSTextField {
        let label = NSTextField(labelWithString: title)
        let field = NSTextField(string: value)
        field.placeholderString = placeholder
        field.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -56).isActive = true
        stack.addArrangedSubview(label)
        stack.addArrangedSubview(field)
        controls[key] = field
        return field
    }
    private func addLabeled(_ title: String, control: NSView, to stack: NSStackView) {
        stack.addArrangedSubview(NSTextField(labelWithString: title))
        stack.addArrangedSubview(control)
    }
    @objc private func toggleChanged(_ sender: NSButton) {
        let on = sender.state == .on
        switch sender.identifier?.rawValue {
        case "dock": Settings.shared.showDockIcon = on
        case "menuBar": Settings.shared.showMenuBarIcon = on
        case "launch": Settings.shared.launchAtLogin = on
        case "hover": Settings.shared.hoverEnabled = on
        case "mouseExit": Settings.shared.hideOnMouseExit = on
        case "hotkey": Settings.shared.hotkeyEnabled = on
        case "tabs": Settings.shared.tabsEnabled = on
        case "cookies": Settings.shared.persistCookies = on
        default: break
        }
    }
    @objc private func sliderChanged(_ sender: NSSlider) {
        guard let key = sender.identifier?.rawValue else { return }
        if let label = controls["label_\(key)"] as? NSTextField, let original = label.stringValue.components(separatedBy: " · ").first { label.stringValue = "\(original) · \(String(format: "%.2g", sender.doubleValue))" }
        switch key {
        case "width": Settings.shared.panelWidth = sender.doubleValue
        case "height": Settings.shared.panelHeight = sender.doubleValue
        case "radius": Settings.shared.cornerRadius = sender.doubleValue
        case "opacity": Settings.shared.opacity = sender.doubleValue
        case "hoverDelay": Settings.shared.hoverDelay = sender.doubleValue
        case "hideDelay": Settings.shared.hideDelay = sender.doubleValue
        default: break
        }
    }
    @objc private func engineChanged(_ sender: NSPopUpButton) { Settings.shared.searchEngine = sender.titleOfSelectedItem ?? "Google" }
    @objc private func textChanged(_ sender: NSTextField) {
        if controls["color"] === sender { Settings.shared.backgroundColor = sender.stringValue }
        else if controls["home"] === sender { Settings.shared.homePage = sender.stringValue }
        else if controls["customSearch"] === sender { Settings.shared.customSearchURL = sender.stringValue }
    }
    func windowWillClose(_ notification: Notification) { window = nil; controls.removeAll(); onClose?() }
}
