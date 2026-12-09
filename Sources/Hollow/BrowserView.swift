import AppKit
import WebKit

final class BrowserView: NSView, WKNavigationDelegate, WKUIDelegate, NSTextFieldDelegate {
    let webView: WKWebView
    private let address = NSTextField()
    private let backButton = NSButton(title: "‹", target: nil, action: nil)
    private let forwardButton = NSButton(title: "›", target: nil, action: nil)
    private let reloadButton = NSButton(title: "↻", target: nil, action: nil)
    private let progress = NSProgressIndicator()
    private let toolbar = NSView()
    private var progressObservation: NSKeyValueObservation?

    override init(frame: CGRect) {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: config)
        super.init(frame: frame)
        wantsLayer = true; layer?.backgroundColor = NSColor.black.cgColor
        toolbar.wantsLayer = true; toolbar.layer?.backgroundColor = NSColor.black.cgColor
        [backButton, forwardButton, reloadButton].forEach { b in
            b.bezelStyle = .texturedRounded; b.isBordered = false; b.font = .systemFont(ofSize: 20); b.target = self
            toolbar.addSubview(b)
        }
        backButton.action = #selector(goBack); forwardButton.action = #selector(goForward); reloadButton.action = #selector(reload)
        address.placeholderString = "Rechercher ou saisir une adresse"; address.font = .systemFont(ofSize: 13)
        address.bezelStyle = .roundedBezel; address.delegate = self; toolbar.addSubview(address)
        progress.isIndeterminate = false; progress.minValue = 0; progress.maxValue = 1; progress.style = .bar; progress.isHidden = true
        addSubview(toolbar); addSubview(progress); addSubview(webView)
        webView.navigationDelegate = self; webView.uiDelegate = self
        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
            DispatchQueue.main.async { self?.progress.doubleValue = view.estimatedProgress; self?.progress.isHidden = view.estimatedProgress >= 1 }
        }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) n’est pas pris en charge") }
    override func layout() {
        super.layout()
        let barH: CGFloat = 42
        toolbar.frame = CGRect(x: 0, y: bounds.height-barH, width: bounds.width, height: barH)
        backButton.frame = CGRect(x: 8, y: 5, width: 30, height: 30); forwardButton.frame = CGRect(x: 40, y: 5, width: 30, height: 30)
        reloadButton.frame = CGRect(x: 74, y: 5, width: 30, height: 30); address.frame = CGRect(x: 110, y: 7, width: max(120,bounds.width-122), height: 28)
        progress.frame = CGRect(x: 0, y: bounds.height-barH-2, width: bounds.width, height: 2)
        webView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height-barH-2)
    }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) { submitAddress(); return true }; return false
    }
    func controlTextDidEndEditing(_ obj: Notification) {}
    private func submitAddress() { if let url = URLParser.parse(address.stringValue, engine: Settings.shared.searchEngine) { webView.load(URLRequest(url: url)); window?.makeFirstResponder(webView) } }
    @objc private func goBack() { if webView.canGoBack { webView.goBack() } }
    @objc private func goForward() { if webView.canGoForward { webView.goForward() } }
    @objc private func reload() { webView.reload() }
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
        case "f":
            if #available(macOS 11.0, *) { webView.find(event.charactersIgnoringModifiers ?? "", configuration: WKFindConfiguration()) }
            return true
        default: return super.performKeyEquivalent(with: event)
        }
    }
}
