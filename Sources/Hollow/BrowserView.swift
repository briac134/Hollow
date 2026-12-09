import AppKit
import WebKit
import QuartzCore

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

final class BrowserView: NSView, WKNavigationDelegate, WKUIDelegate, NSTextFieldDelegate, WKScriptMessageHandler {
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
    private var menuPopoverOpen = false
    private var menuObservers: [NSObjectProtocol] = []
    private(set) var isInElementFullscreen = false

    private static let fullscreenScript = #"""
    (() => {
      let active = null;
      const notify = value => { try { window.webkit.messageHandlers.hollowFullscreen.postMessage(!!value); } catch (_) {} };
      const leave = () => {
        if (!active) return;
        active.classList.remove('__hollow_element_fullscreen');
        active = null;
        document.documentElement.classList.remove('__hollow_fullscreen_active');
        document.dispatchEvent(new Event('fullscreenchange', {bubbles:true}));
        document.dispatchEvent(new Event('webkitfullscreenchange', {bubbles:true}));
        notify(false);
      };
      const enter = element => {
        if (!element) return Promise.reject(new TypeError('Element required'));
        if (active && active !== element) leave();
        active = element;
        active.classList.add('__hollow_element_fullscreen');
        document.documentElement.classList.add('__hollow_fullscreen_active');
        document.dispatchEvent(new Event('fullscreenchange', {bubbles:true}));
        document.dispatchEvent(new Event('webkitfullscreenchange', {bubbles:true}));
        notify(true);
        return Promise.resolve();
      };
      const installStyle = () => {
        const style = document.createElement('style');
        style.textContent = '.__hollow_element_fullscreen{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;max-width:none!important;max-height:none!important;margin:0!important;z-index:2147483647!important;background:#000!important;object-fit:contain!important}';
        document.documentElement.appendChild(style);
      };
      if (document.documentElement) installStyle();
      else document.addEventListener('DOMContentLoaded', installStyle, {once:true});
      try { Object.defineProperty(Element.prototype, 'requestFullscreen', {configurable:true,value:function(){return enter(this)}}); } catch (_) {}
      try { Object.defineProperty(Element.prototype, 'webkitRequestFullscreen', {configurable:true,value:function(){return enter(this)}}); } catch (_) {}
      try { Object.defineProperty(HTMLVideoElement.prototype, 'webkitEnterFullscreen', {configurable:true,value:function(){enter(this)}}); } catch (_) {}
      try { Object.defineProperty(Document.prototype, 'exitFullscreen', {configurable:true,value:function(){leave();return Promise.resolve()}}); } catch (_) {}
      try { Object.defineProperty(Document.prototype, 'webkitExitFullscreen', {configurable:true,value:function(){leave()}}); } catch (_) {}
      try { Object.defineProperty(Document.prototype, 'fullscreenElement', {configurable:true,get:function(){return active}}); } catch (_) {}
      try { Object.defineProperty(Document.prototype, 'webkitFullscreenElement', {configurable:true,get:function(){return active}}); } catch (_) {}
      try { Object.defineProperty(Document.prototype, 'webkitIsFullScreen', {configurable:true,get:function(){return !!active}}); } catch (_) {}
      document.addEventListener('keydown', event => { if (event.key === 'Escape' && active) { event.preventDefault(); event.stopImmediatePropagation(); leave(); } }, true);
    })();
    """#

    override init(frame: CGRect) {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = Settings.shared.persistCookies ? .default() : .nonPersistent()
        webView = WKWebView(frame: .zero, configuration: config)
        super.init(frame: frame)
        // Rebuild with this view as a weak message target, avoiding a content-controller retain cycle.
        webView = WKWebView(frame: .zero, configuration: Self.makeConfiguration(persistCookies: Settings.shared.persistCookies, handler: self))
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
        address.alignment = .left
        address.cell?.usesSingleLineMode = true
        address.cell?.lineBreakMode = .byTruncatingTail
        address.cell?.wraps = false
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
        observeProgress(of: webView)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged(_:)), name: .hollowSettingsChanged, object: nil)
        for name in ["NSMenuDidBeginTrackingNotification", "NSPopoverWillShowNotification"] {
            menuObservers.append(NotificationCenter.default.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { [weak self] _ in self?.menuPopoverOpen = true })
        }
        for name in ["NSMenuDidEndTrackingNotification", "NSPopoverDidCloseNotification"] {
            menuObservers.append(NotificationCenter.default.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { [weak self] _ in self?.menuPopoverOpen = false })
        }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.webView.url == nil else { return }
            self.loadHome()
        }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) n’est pas pris en charge") }

    private static func makeConfiguration(persistCookies: Bool, handler: WKScriptMessageHandler?) -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = persistCookies ? .default() : .nonPersistent()
        let controller = WKUserContentController()
        let script = WKUserScript(source: fullscreenScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        controller.addUserScript(script)
        if let handler { controller.add(WeakScriptMessageHandler(handler), name: "hollowFullscreen") }
        config.userContentController = controller
        return config
    }
    private func configureWebView(_ view: WKWebView) { view.navigationDelegate = self; view.uiDelegate = self }
    private func observeProgress(of view: WKWebView) {
        progressObservation = view.observe(\.estimatedProgress, options: [.new]) { [weak self] observed, _ in
            DispatchQueue.main.async {
                self?.progress.doubleValue = observed.estimatedProgress
                self?.progress.isHidden = observed.estimatedProgress >= 1
            }
        }
    }
    override func layout() {
        super.layout()
        if isInElementFullscreen {
            toolbar.isHidden = true
            progress.isHidden = true
            webContainer.frame = bounds
        } else {
            toolbar.isHidden = false
            let barH: CGFloat = 48
            let screen = window?.screen ?? NSScreen.main
            let notchHeight = screen.map { NotchGeometry.rect(on: $0).height } ?? 32
            let safeTop = max(max(screen?.safeAreaInsets.top ?? 0, notchHeight), 32) // menu-bar-height fallback
            let toolbarY = max(10, bounds.height - safeTop - barH)
            toolbar.frame = CGRect(x: 0, y: toolbarY, width: bounds.width, height: barH)
            backButton.frame = CGRect(x: 10, y: 9, width: 26, height: 28)
            forwardButton.frame = CGRect(x: 38, y: 9, width: 26, height: 28)
            reloadButton.frame = CGRect(x: 68, y: 9, width: 26, height: 28)
            settingsButton.frame = CGRect(x: bounds.width - 38, y: 9, width: 28, height: 28)
            address.frame = CGRect(x: 101, y: 10, width: max(80, bounds.width - 148), height: 28)
            progress.frame = CGRect(x: 0, y: toolbarY - 2, width: bounds.width, height: 2)
            webContainer.frame = CGRect(x: 10, y: 10, width: max(0, bounds.width - 20), height: max(0, toolbarY - 20))
        }
        webView.frame = webContainer.bounds
        (window as? NotchPanel)?.updateShape()
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self, userInfo: nil))
    }
    override func mouseExited(with event: NSEvent) { scheduleCollapse() }
    override func mouseEntered(with event: NSEvent) { exitTimer?.cancel(); exitTimer = nil }
    func pointerMovedOutsidePanel() { scheduleCollapse() }
    private func scheduleCollapse() {
        guard Settings.shared.hideOnMouseExit, exitTimer == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.exitTimer = nil
            guard let window = self.window, !window.frame.contains(NSEvent.mouseLocation),
                  !self.isInElementFullscreen, !self.menuPopoverOpen, NSEvent.pressedMouseButtons == 0,
                  window.attachedSheet == nil, NSApp.currentEvent?.type != .leftMouseDown,
                  NSApp.currentEvent?.type != .rightMouseDown else { return }
            NotificationCenter.default.post(name: .hollowEscape, object: nil)
        }
        exitTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, Settings.shared.hideDelay), execute: work)
    }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) { submitAddress(); return true }
        return false
    }
    func controlTextDidEndEditing(_ obj: Notification) {}
    private func submitAddress() {
        if let url = URLParser.parse(address.stringValue, engine: Settings.shared.searchEngine) {
            webView.load(URLRequest(url: url))
            window?.makeFirstResponder(webView)
        }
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
            let replacement = WKWebView(frame: webView.frame, configuration: Self.makeConfiguration(persistCookies: configuredPersistCookies, handler: self))
            configureWebView(replacement)
            if let url = webView.url { replacement.load(URLRequest(url: url)) } else { loadHome(in: replacement) }
            progressObservation?.invalidate()
            webView.removeFromSuperview()
            webView = replacement
            webContainer.addSubview(replacement)
            replacement.frame = webContainer.bounds
            observeProgress(of: replacement)
        }
        needsLayout = true
    }
    private static func color(from hex: String) -> NSColor {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let number = UInt32(value, radix: 16) else { return .black }
        return NSColor(calibratedRed: CGFloat((number >> 16) & 255) / 255, green: CGFloat((number >> 8) & 255) / 255, blue: CGFloat(number & 255) / 255, alpha: 1)
    }
    func focusAddress() { window?.makeFirstResponder(address); address.selectText(nil) }
    func loadHome() { loadHome(in: webView) }
    private func loadHome(in view: WKWebView) {
        let configuredHome = Settings.shared.homePage.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = URLParser.parse(configuredHome, engine: Settings.shared.searchEngine)
            ?? URL(string: "https://www.google.com")!
        view.load(URLRequest(url: url))
    }
    func load(_ url: URL) { webView.load(URLRequest(url: url)) }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "hollowFullscreen", let active = message.body as? Bool else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isInElementFullscreen = active
            self.exitTimer?.cancel()
            self.needsLayout = true
            self.layoutSubtreeIfNeeded()
        }
    }
    func exitElementFullscreen() {
        guard isInElementFullscreen else { return }
        webView.evaluateJavaScript("document.exitFullscreen && document.exitFullscreen(); document.webkitExitFullscreen && document.webkitExitFullscreen();")
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }; return nil
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { address.stringValue = webView.url?.absoluteString ?? "" }
    func zoom(by factor: CGFloat) { webView.pageZoom = max(0.5, min(2.0, webView.pageZoom + factor)) }
    deinit { menuObservers.forEach { NotificationCenter.default.removeObserver($0) } }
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
