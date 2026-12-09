import AppKit
import WebKit

final class SettingsWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    func show() {
        if let window { window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return }
        let w = NSWindow(contentRect: CGRect(x: 0,y: 0,width: 500,height: 470), styleMask: [.titled,.closable], backing: .buffered, defer: false)
        w.title = "Réglages de Hollow"; w.center(); w.isReleasedWhenClosed = false; w.delegate = self
        let root = NSStackView(); root.orientation = .vertical; root.alignment = .leading; root.spacing = 13; root.edgeInsets = NSEdgeInsets(top: 22,left: 22,bottom: 22,right: 22)
        let title = NSTextField(labelWithString: "Général & déclenchement"); title.font = .boldSystemFont(ofSize: 18); root.addArrangedSubview(title)
        root.addArrangedSubview(toggle("Afficher l’icône du Dock", key: "dock"))
        root.addArrangedSubview(toggle("Afficher la barre d’encoche au repos", key: "idle"))
        root.addArrangedSubview(toggle("Ouvrir au survol", key: "hover"))
        root.addArrangedSubview(toggle("Raccourci ⌥Espace", key: "hotkey"))
        root.addArrangedSubview(toggle("Épingler au clic", key: "pin"))
        root.addArrangedSubview(toggle("Activer les onglets (aperçu)", key: "tabs"))
        root.addArrangedSubview(label("Largeur du panneau")); root.addArrangedSubview(slider(450, 1100, Settings.shared.panelWidth, #selector(widthChanged)))
        root.addArrangedSubview(label("Hauteur du panneau")); root.addArrangedSubview(slider(250, 800, Settings.shared.panelHeight, #selector(heightChanged)))
        let engine = NSPopUpButton(); engine.addItems(withTitles: ["Google","DuckDuckGo","Bing","Brave","Ecosia"]); engine.selectItem(withTitle: Settings.shared.searchEngine); engine.target = self; engine.action = #selector(engineChanged(_:)); root.addArrangedSubview(engine)
        let home = NSTextField(string: Settings.shared.homePage); home.placeholderString = "Page d’accueil (about:blank)"; home.target = self; home.action = #selector(homeChanged(_:)); root.addArrangedSubview(home)
        root.addArrangedSubview(toggle("JavaScript activé", key: "js"))
        let clear = NSButton(title: "Effacer les données de navigation…", target: self, action: #selector(clearData)); root.addArrangedSubview(clear)
        let scroll = NSScrollView(); scroll.documentView = root; scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true; w.contentView = scroll
        window = w; w.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    }
    private func label(_ text: String) -> NSTextField { NSTextField(labelWithString: text) }
    private func toggle(_ text: String, key: String) -> NSButton {
        let b = NSButton(checkboxWithTitle: text, target: self, action: #selector(toggleChanged(_:))); b.identifier = NSUserInterfaceItemIdentifier(key)
        let value: Bool
        switch key { case "dock": value = Settings.shared.showDockIcon; case "idle": value = Settings.shared.idleBar; case "hover": value = Settings.shared.hoverEnabled; case "hotkey": value = Settings.shared.hotkeyEnabled; case "pin": value = Settings.shared.clickToPin; case "tabs": value = Settings.shared.tabsEnabled; default: value = Settings.shared.javaScript }
        b.state = value ? .on : .off; return b
    }
    private func slider(_ min: Double,_ max: Double,_ val: Double,_ action: Selector) -> NSSlider { let s = NSSlider(value: val, minValue: min, maxValue: max, target: self, action: action); s.widthAnchor.constraint(equalToConstant: 440).isActive = true; return s }
    @objc private func toggleChanged(_ sender: NSButton) {
        let value = sender.state == .on
        switch sender.identifier?.rawValue { case "dock": Settings.shared.showDockIcon = value; NSApp.setActivationPolicy(value ? .regular : .accessory); case "idle": Settings.shared.idleBar = value; case "hover": Settings.shared.hoverEnabled = value; case "hotkey": Settings.shared.hotkeyEnabled = value; case "pin": Settings.shared.clickToPin = value; case "tabs": Settings.shared.tabsEnabled = value; default: Settings.shared.javaScript = value }
    }
    @objc private func widthChanged(_ s: NSSlider) { Settings.shared.panelWidth = s.doubleValue }
    @objc private func heightChanged(_ s: NSSlider) { Settings.shared.panelHeight = s.doubleValue }
    @objc private func engineChanged(_ b: NSPopUpButton) { Settings.shared.searchEngine = b.titleOfSelectedItem ?? "Google" }
    @objc private func homeChanged(_ f: NSTextField) { Settings.shared.homePage = f.stringValue }
    @objc private func clearData() {
        let alert = NSAlert(); alert.messageText = "Effacer les données web ?"; alert.informativeText = "Les cookies, caches et données de sites seront supprimés."; alert.addButton(withTitle: "Effacer"); alert.addButton(withTitle: "Annuler")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let types = WKWebsiteDataStore.allWebsiteDataTypes(); WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: Date.distantPast) {}
    }
    func windowWillClose(_ notification: Notification) { window = nil }
}
