import AppKit
import WebKit
import QuartzCore

final class BrowserView: NSView, WKNavigationDelegate, WKUIDelegate, NSTextFieldDelegate {
    private(set) var webView: WKWebView
    private let address = NSTextField()
    private let backButton = NSButton(title: "", target: nil, action: nil)
    private let forwardButton = NSButton(title: "", target: nil, action: nil)
    private let reloadButton = NSButton(title: "", target: nil, action: nil)
    private let settingsButton = NSButton(title: "", target: nil, action: nil)
    private let progress = NSProgressIndicator()
    private let toolbar = NSView()
    private let webContainer = NSView()
    private var progressObservation: NSKeyValueObservation?
    private var exitTimer: DispatchWorkItem?
    private var configuredPersistCookies = Settings.shared.persistCookies

    override init(frame: CGRect) {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = Settings.shared.persistCookies ? .default() : .nonPersistent()
        webView = WKWebView(frame: .zero, configuration: config)
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        toolbar.wantsLayer = true
        toolbar.layer?.backgroundColor = NSColor.black.cgColor
        for (button, symbol, action) in [(backButton, "chevron.left", #selector(goBack)), (forwardButton, "chevron.right", #selector(goForward)), (reloadButton, "arrow.clockwise", #selector(reload)), (settingsButton, "gearshape", #selector(openSettings))] {
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            button.image?.isTemplate = true
            button.contentTintColor = NSColor(white: 0.66, alpha: 1)
            button.isBordered = false
            button.focusRingType = .none
            button.target = self
            button.action = action
            toolbar.addSubview(button)
        }
        address.placeholderString = "Rechercher ou saisir une adresse"
        address.font = .systemFont(ofSize: 13)
        address.textColor = .white
        address.drawsBackground = true
        address.backgroundColor = NSColor(calibratedRed: 0.11, green: 0.11, blue: 0.12, alpha: 1)
        address.isBezeled = false
        address.isBordered = false
        address.focusRingType = .none
        address.wantsLayer = true
        address.layer?.cornerRadius = 9
        address.layer?.masksToBounds = true
        address.delegate = self
        address.alignment = .center
        address.cell?.usesSingleLineMode = true
        toolbar.addSubview(address)
        progress.isIndeterminate = false
        progress.minValue = 0
        progress.maxValue = 1
        progress.style = .bar
        progress.isHidden = true
        webContainer.wantsLayer = true
        webContainer.layer?.cornerRadius = 12
        webContainer.layer?.masksToBounds = true
        addSubview(toolbar)
        addSubview(progress)
        addSubview(webContainer)
        webContainer.addSubview(webView)
        configureWebView(webView)
        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
            DispatchQueue.main.async {
                self?.progress.doubleValue = view.estimatedProgress
                self?.progress.isHidden = view.estimatedProgress >= 1
            }
        }
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged(_:)), name: .hollowSettingsChanged, object: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) n’est pas pris en charge") }
    private func configureWebView(_ view: WKWebView) {
        view.navigationDelegate = self
        view.uiDelegate = self
    }
    override func layout() {
        super.layout()
        let barH: CGFloat = 48
        toolbar.frame = CGRect(x: 0, y: bounds.height - barH, width: bounds.width, height: barH)
        backButton.frame = CGRect(x: 10, y: 9, width: 26, height: 28)
        forwardButton.frame = CGRect(x: 38, y: 9, width: 26, height: 28)
        reloadButton.frame = CGRect(x: 68, y: 9, width: 26, height: 28)
        settingsButton.frame = CGRect(x: bounds.width - 38, y: 9, width: 28, height: 28)
        address.frame = CGRect(x: 101, y: 10, width: max(80, bounds.width - 148), height: 28)
        progress.frame = CGRect(x: 0, y: bounds.height - barH - 2, width: bounds.width, height: 2)
        webContainer.frame = CGRect(x: 10, y: 10, width: max(0, bounds.width - 20), height: max(0, bounds.height - barH - 20))
        webView.frame = webContainer.bounds
        (window as? NotchPanel)?.updateShape()
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self, userInfo: nil)
        addTrackingArea(area)
    }
    override func mouseExited(with event: NSEvent) {
        guard Settings.shared.hideOnMouseExit else { return }
        exitTimer?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let window = self.window, !window.frame.contains(NSEvent.mouseLocation) else { return }
            NotificationCenter.default.post(name: .hollowEscape, object: nil)
        }
        exitTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Settings.shared.hideDelay, execute: work)
    }
    override func mouseEntered(with event: NSEvent) { exitTimer?.cancel() }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) { submitAddress(); return true }
        return false
    }
    func controlTextDidEndEditing(_ obj: Notification) {}
    private func submitAddress() {
        if let url = URLParser.parse(address.stringValue, engine: Settings.shared.searchEngine) { webView.load(URLRequest(url: url)); window?.makeFirstResponder(webView) }
    }
    @objc private func goBack() { if webView.canGoBack { webView.goBack() } }
    @objc private func goForward() { if webView.canGoForward { webView.goForward() } }
    @objc private func reload() { webView.reload() }
    @objc private func openSettings() { NotificationCenter.default.post(name: .hollowOpenSettings, object: nil) }
    @objc private func settingsChanged(_ notification: Notification) {
        let color = Self.color(from: Settings.shared.backgroundColor)
        layer?.backgroundColor = color.cgColor
        toolbar.layer?.backgroundColor = color.cgColor
        webContainer.layer?.cornerRadius = CGFloat(Settings.shared.cornerRadius)
        if configuredPersistCookies != Settings.shared.persistCookies {
            configuredPersistCookies = Settings.shared.persistCookies
            let config = WKWebViewConfiguration()
            config.websiteDataStore = Settings.shared.persistCookies ? .default() : .nonPersistent()
            progressObservation?.invalidate()
            let replacement = WKWebView(frame: webView.frame, configuration: config)
            configureWebView(replacement)
            if let url = webView.url { replacement.load(URLRequest(url: url)) }
            webView.removeFromSuperview()
            webView = replacement
            webContainer.addSubview(replacement)
            replacement.frame = webContainer.bounds
            progressObservation = replacement.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                DispatchQueue.main.async { self?.progress.doubleValue = view.estimatedProgress; self?.progress.isHidden = view.estimatedProgress >= 1 }
            }
        }
    }
    private static func color(from hex: String) -> NSColor {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let number = UInt32(value, radix: 16) else { return .black }
        return NSColor(calibratedRed: CGFloat((number >> 16) & 255) / 255, green: CGFloat((number >> 8) & 255) / 255, blue: CGFloat(number & 255) / 255, alpha: 1)
    }
    func focusAddress() { window?.makeFirstResponder(address); address.selectText(nil) }
    func loadHome() { if let url = URL(string: Settings.shared.homePage) { webView.load(URLRequest(url: url)) } }
    func load(_ url: URL) { webView.load(URLRequest(url: url)) }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? { if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }; return nil }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { address.stringValue = webView.url?.absoluteString ?? "" }
    func zoom(by factor: CGFloat) { webView.pageZoom = max(0.5, min(2.0, webView.pageZoom + factor)) }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.contains(.command) else { return super.performKeyEquivalent(with: event) }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "l": focusAddress(); return true
        case "[": goBack(); return true
        case "]": goForward(); return true
        case "r": reload(); return true
        case "+", "=": zoom(by: 0.1); return true
        case "-": zoom(by: -0.1); return true
        case "0": webView.pageZoom = 1; return true
        default: return super.performKeyEquivalent(with: event)
        }
    }
}
