import AppKit
import WebKit
import QuartzCore

private final class PaddedAddressCell: NSTextFieldCell {
    override func drawingRect(forBounds rect: NSRect) -> NSRect { rect.insetBy(dx: 12, dy: 0) }
}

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
    private let tabBar = NSView()
    private let webContainer = NSView()
    private let starButton = NSButton(title: "", target: nil, action: nil)
    private let hideButton = NSButton(title: "", target: nil, action: nil)
    private var tabs: [WKWebView] = []
    private var activeTabIndex = 0
    private var tabButtons: [NSButton] = []
    private var tabCloseButtons: [NSButton] = []
    private var progressObservation: NSKeyValueObservation?
    private var exitTimer: DispatchWorkItem?
    private var configuredPersistCookies = Settings.shared.persistCookies
    private var menuPopoverOpen = false
    var settingsPresentationHandler: (() -> Bool)?
    private var menuObservers: [NSObjectProtocol] = []
    private(set) var isInElementFullscreen = false

    private static let fullscreenScript = #"""
    (() => {
      let active = null;
      const className = '__hollow_element_fullscreen';
      const ancestorName = '__hollow_fullscreen_ancestor';
      const notify = value => { try { window.webkit.messageHandlers.hollowFullscreen.postMessage(!!value); } catch (_) {} };
      const dispatch = element => {
        const target = element || document;
        try { target.dispatchEvent(new Event('fullscreenchange', {bubbles:true})); } catch (_) {}
        try { target.dispatchEvent(new Event('webkitfullscreenchange', {bubbles:true})); } catch (_) {}
        if (target !== document) {
          document.dispatchEvent(new Event('fullscreenchange', {bubbles:true}));
          document.dispatchEvent(new Event('webkitfullscreenchange', {bubbles:true}));
        }
      };
      const neutralizeAncestors = element => {
        let node = element && element.parentElement;
        while (node && node !== document.documentElement) { node.classList.add(ancestorName); node = node.parentElement; }
      };
      const clearAncestors = () => document.querySelectorAll('.' + ancestorName).forEach(node => node.classList.remove(ancestorName));
      const leave = () => {
        if (!active) return;
        const old = active;
        old.classList.remove(className);
        active = null;
        document.documentElement.classList.remove('__hollow_fullscreen_active');
        clearAncestors();
        dispatch(old);
        notify(false);
        try { if (old.tagName === 'IFRAME' && old.contentWindow) old.contentWindow.postMessage({__hollowExitFullscreen:true}, '*'); } catch (_) {}
        try { if (window.parent !== window) window.parent.postMessage({__hollowFullscreen: false}, '*'); } catch (_) {}
      };
      const enter = element => {
        if (!element) return Promise.reject(new TypeError('Element required'));
        if (active && active !== element) leave();
        active = element;
        document.documentElement.classList.add('__hollow_fullscreen_active');
        neutralizeAncestors(element);
        element.classList.add(className);
        dispatch(element);
        notify(true);
        try { if (window.parent !== window) window.parent.postMessage({__hollowFullscreen: true}, '*'); } catch (_) {}
        return Promise.resolve();
      };
      const installStyle = () => {
        if (document.getElementById('__hollow_fullscreen_style')) return;
        const style = document.createElement('style'); style.id = '__hollow_fullscreen_style';
        style.textContent = 'html.__hollow_fullscreen_active,html.__hollow_fullscreen_active body{overflow:hidden!important}.' + ancestorName + '{transform:none!important;filter:none!important;perspective:none!important;contain:none!important;overflow:visible!important;z-index:auto!important}.' + className + '{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;max-width:none!important;max-height:none!important;margin:0!important;padding:0!important;z-index:2147483647!important;background:#000!important;object-fit:contain!important}';
        (document.documentElement || document.head).appendChild(style);
      };
      if (document.documentElement) installStyle(); else document.addEventListener('DOMContentLoaded', installStyle, {once:true});
      try { Object.defineProperty(Element.prototype, 'requestFullscreen', {configurable:true,value:function(){return enter(this)}}); } catch (_) {}
      try { Object.defineProperty(Element.prototype, 'webkitRequestFullscreen', {configurable:true,value:function(){return enter(this)}}); } catch (_) {}
      try { Object.defineProperty(Element.prototype, 'webkitRequestFullScreen', {configurable:true,value:function(){return enter(this)}}); } catch (_) {}
      if (window.HTMLVideoElement) {
        try { Object.defineProperty(HTMLVideoElement.prototype, 'webkitEnterFullscreen', {configurable:true,value:function(){enter(this)}}); } catch (_) {}
        try { Object.defineProperty(HTMLVideoElement.prototype, 'webkitEnterFullScreen', {configurable:true,value:function(){enter(this)}}); } catch (_) {}
      }
      const exit = function(){leave();return Promise.resolve()};
      for (const name of ['exitFullscreen','webkitExitFullscreen','webkitCancelFullScreen']) { try { Object.defineProperty(Document.prototype, name, {configurable:true,value:exit}); } catch (_) {} }
      for (const name of ['fullscreenElement','webkitFullscreenElement','webkitCurrentFullScreenElement']) { try { Object.defineProperty(Document.prototype, name, {configurable:true,get:function(){return active}}); } catch (_) {} }
      try { Object.defineProperty(Document.prototype, 'fullscreenEnabled', {configurable:true,get:function(){return true}}); } catch (_) {}
      try { Object.defineProperty(Document.prototype, 'webkitFullscreenEnabled', {configurable:true,get:function(){return true}}); } catch (_) {}
      try { Object.defineProperty(Document.prototype, 'webkitIsFullScreen', {configurable:true,get:function(){return !!active}}); } catch (_) {}
      window.addEventListener('message', event => {
        if (!event.data || !event.source) return;
        if (event.data.__hollowExitFullscreen === true && event.source === window.parent) { leave(); return; }
        const frame = Array.from(document.querySelectorAll('iframe')).find(item => item.contentWindow === event.source);
        if (!frame) return;
        if (event.data.__hollowExitFullscreen === true) { leave(); return; }
        if (typeof event.data.__hollowFullscreen === 'boolean') {
          if (event.data.__hollowFullscreen) enter(frame); else if (active === frame) leave();
        }
      });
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
        starButton.setButtonType(.toggle)
        for (button, symbol, action) in [(backButton, "chevron.left", #selector(goBack)), (forwardButton, "chevron.right", #selector(goForward)), (reloadButton, "arrow.clockwise", #selector(reload)), (settingsButton, "gearshape", #selector(openSettings)), (starButton, "star", #selector(toggleBookmark)), (hideButton, "eye.slash", #selector(hidePanel))] {
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            button.image?.isTemplate = true
            button.contentTintColor = NSColor(white: 0.70, alpha: 1)
            button.image?.size = NSSize(width: 13, height: 13)
            button.isBordered = false
            button.focusRingType = .none
            button.target = self
            button.action = action
            toolbar.addSubview(button)
        }
        address.cell = PaddedAddressCell(textCell: "")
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
        address.cell?.lineBreakMode = .byTruncatingMiddle
        address.cell?.wraps = false
        toolbar.addSubview(address)
        progress.isIndeterminate = false
        progress.minValue = 0
        progress.maxValue = 1
        progress.style = .bar
        progress.isHidden = true
        webContainer.wantsLayer = true
        webContainer.layer?.cornerRadius = 16
        webContainer.layer?.masksToBounds = true
        addSubview(tabBar)
        tabBar.wantsLayer = true
        tabBar.layer?.backgroundColor = NSColor.black.cgColor
        addSubview(toolbar)
        addSubview(progress)
        addSubview(webContainer)
        webContainer.addSubview(webView)
        tabs = [webView]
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
        if #available(macOS 12.3, *) {
            config.preferences.isElementFullscreenEnabled = false
        }
        let controller = WKUserContentController()
        let script = WKUserScript(source: fullscreenScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        controller.addUserScript(script)
        if let handler { controller.add(WeakScriptMessageHandler(handler), name: "hollowFullscreen") }
        config.userContentController = controller
        return config
    }
    private func configureWebView(_ view: WKWebView) { view.navigationDelegate = self; view.uiDelegate = self }
    private func observeProgress(of view: WKWebView) {
        progressObservation?.invalidate()
        progressObservation = view.observe(\.estimatedProgress, options: [.new]) { [weak self, weak view] observed, _ in
            DispatchQueue.main.async {
                guard let self, let view, view === self.webView else { return }
                self.progress.doubleValue = observed.estimatedProgress
                self.progress.isHidden = observed.estimatedProgress >= 1
            }
        }
    }
    override func layout() {
        super.layout()
        if isInElementFullscreen {
            tabBar.isHidden = true
            toolbar.isHidden = true
            progress.isHidden = true
            webContainer.frame = bounds
        } else {
            toolbar.isHidden = false
            let screen = window?.screen ?? NSScreen.main
            let notchHeight = screen.map { NotchGeometry.rect(on: $0).height } ?? 32
            let safeTop = max(max(screen?.safeAreaInsets.top ?? 0, notchHeight), 32)
            let tabsVisible = Settings.shared.tabsEnabled
            let controlTop = bounds.height - safeTop - 8
            let tabsHeight: CGFloat = 28
            let toolbarHeight: CGFloat = 38
            let tabsY = controlTop - tabsHeight
            let toolbarY = tabsVisible ? tabsY - 5 - toolbarHeight : controlTop - toolbarHeight
            tabBar.isHidden = !tabsVisible
            tabBar.frame = CGRect(x: 8, y: tabsY, width: max(0, bounds.width - 16), height: tabsHeight)
            toolbar.frame = CGRect(x: 0, y: toolbarY, width: bounds.width, height: toolbarHeight)
            backButton.frame = CGRect(x: 7, y: 5, width: 22, height: 27)
            forwardButton.frame = CGRect(x: 29, y: 5, width: 22, height: 27)
            reloadButton.frame = CGRect(x: 51, y: 5, width: 22, height: 27)
            hideButton.frame = CGRect(x: bounds.width - 31, y: 5, width: 24, height: 27)
            settingsButton.frame = CGRect(x: bounds.width - 56, y: 5, width: 24, height: 27)
            starButton.frame = CGRect(x: bounds.width - 81, y: 5, width: 24, height: 27)
            address.frame = CGRect(x: 76, y: 4, width: max(80, bounds.width - 164), height: 30)
            progress.frame = CGRect(x: 7, y: toolbarY - 2, width: max(0, bounds.width - 14), height: 2)
            webContainer.frame = CGRect(x: 7, y: 7, width: max(0, bounds.width - 14), height: max(0, toolbarY - 14))
            layoutTabControls()
        }
        webView.frame = webContainer.bounds
        (window as? NotchPanel)?.updateShape()
    }
    private func layoutTabControls() {
        tabButtons.forEach { $0.removeFromSuperview() }
        tabCloseButtons.forEach { $0.removeFromSuperview() }
        tabButtons.removeAll()
        tabCloseButtons.removeAll()
        guard Settings.shared.tabsEnabled else { return }
        var x: CGFloat = 0
        let rightControlsWidth: CGFloat = 72
        let available = max(0, tabBar.bounds.width - rightControlsWidth)
        let pillWidth = min(180, max(92, (available - CGFloat(max(0, tabs.count - 1) * 6)) / CGFloat(max(1, tabs.count))))
        for (index, tab) in tabs.enumerated() {
            guard x + pillWidth <= available + 1 else { break }
            let title = (tab.title?.isEmpty == false ? tab.title : nil) ?? (tab.url?.host ?? "New Tab")
            let pill = NSButton(title: title, target: self, action: #selector(selectTab(_:)))
            pill.tag = index
            pill.alignment = .left
            pill.font = .systemFont(ofSize: 11)
            pill.contentTintColor = .white
            pill.state = index == activeTabIndex ? .on : .off
            pill.isBordered = false
            pill.wantsLayer = true
            pill.layer?.backgroundColor = NSColor(calibratedWhite: 0.13, alpha: 1).cgColor
            pill.layer?.cornerRadius = 10
            pill.frame = CGRect(x: x, y: 1, width: pillWidth, height: 26)
            tabBar.addSubview(pill)
            let close = NSButton(title: "×", target: self, action: #selector(closeTab(_:)))
            close.tag = index
            close.isBordered = false
            close.font = .systemFont(ofSize: 12)
            close.contentTintColor = NSColor(white: 0.7, alpha: 1)
            close.frame = CGRect(x: x + pillWidth - 25, y: 3, width: 22, height: 22)
            tabBar.addSubview(close)
            tabButtons.append(pill)
            tabCloseButtons.append(close)
            x += pillWidth + 6
        }
        let plus = NSButton(title: "+", target: self, action: #selector(addTab))
        plus.isBordered = false
        plus.contentTintColor = .white
        plus.frame = CGRect(x: max(x, tabBar.bounds.width - 64), y: 1, width: 27, height: 26)
        tabBar.addSubview(plus)
        let collapse = NSButton(title: "⌄", target: self, action: #selector(hidePanel))
        collapse.isBordered = false
        collapse.contentTintColor = NSColor(white: 0.7, alpha: 1)
        collapse.frame = CGRect(x: tabBar.bounds.width - 32, y: 1, width: 27, height: 26)
        tabBar.addSubview(collapse)
    }

    @objc private func selectTab(_ sender: NSButton) {
        guard tabs.indices.contains(sender.tag), sender.tag != activeTabIndex else { return }
        webView.removeFromSuperview()
        activeTabIndex = sender.tag
        webView = tabs[activeTabIndex]
        webContainer.addSubview(webView)
        configureWebView(webView)
        observeProgress(of: webView)
        webView.frame = webContainer.bounds
        address.stringValue = webView.url?.absoluteString ?? ""
        needsLayout = true
    }
    @objc private func addTab() {
        let newView = WKWebView(frame: .zero, configuration: Self.makeConfiguration(persistCookies: Settings.shared.persistCookies, handler: self))
        configureWebView(newView)
        tabs.append(newView)
        webView.removeFromSuperview()
        activeTabIndex = tabs.count - 1
        webView = newView
        webContainer.addSubview(newView)
        observeProgress(of: newView)
        loadHome(in: newView)
        address.stringValue = ""
        needsLayout = true
    }
    @objc private func closeTab(_ sender: NSButton) {
        guard tabs.count > 1, tabs.indices.contains(sender.tag) else { return }
        let removed = tabs.remove(at: sender.tag)
        removed.removeFromSuperview()
        if sender.tag == activeTabIndex {
            activeTabIndex = min(sender.tag, tabs.count - 1)
            webView.removeFromSuperview()
            webView = tabs[activeTabIndex]
            webContainer.addSubview(webView)
            observeProgress(of: webView)
            address.stringValue = webView.url?.absoluteString ?? ""
        } else if sender.tag < activeTabIndex { activeTabIndex -= 1 }
        if sender.tag == activeTabIndex || tabs.indices.contains(activeTabIndex) {
            address.stringValue = webView.url?.absoluteString ?? ""
        }
        needsLayout = true
    }
    @objc private func toggleBookmark() {
        let saved = starButton.state == .on
        starButton.state = saved ? .off : .on
        starButton.contentTintColor = saved ? NSColor(white: 0.7, alpha: 1) : NSColor.systemYellow
    }
    @objc private func hidePanel() { NotificationCenter.default.post(name: .hollowEscape, object: nil) }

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
            guard self.settingsPresentationHandler?() != true,
                  let window = self.window, !window.frame.contains(NSEvent.mouseLocation),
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
        webContainer.layer?.cornerRadius = 16
        if configuredPersistCookies != Settings.shared.persistCookies {
            configuredPersistCookies = Settings.shared.persistCookies
            let replacement = WKWebView(frame: webView.frame, configuration: Self.makeConfiguration(persistCookies: configuredPersistCookies, handler: self))
            configureWebView(replacement)
            if let url = webView.url { replacement.load(URLRequest(url: url)) } else { loadHome(in: replacement) }
            progressObservation?.invalidate()
            webView.removeFromSuperview()
            webView = replacement
            tabs[activeTabIndex] = replacement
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
            if (active) { self.exitTimer = nil }
            self.needsLayout = true
            self.layoutSubtreeIfNeeded()
        }
    }
    func exitElementFullscreen() {
        guard isInElementFullscreen else { return }
        webView.evaluateJavaScript("document.exitFullscreen && document.exitFullscreen(); document.webkitExitFullscreen && document.webkitExitFullscreen(); document.querySelectorAll('iframe').forEach(f => { try { f.contentWindow.postMessage({__hollowExitFullscreen:true}, '*'); } catch (_) {} });")
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }; return nil
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { if webView === self.webView { address.stringValue = webView.url?.absoluteString ?? "" }; needsLayout = true }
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
