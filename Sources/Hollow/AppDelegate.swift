import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var panelController: PanelController!
    private var hoverMonitor: HoverMonitor!
    private var hotKey: HotKey!
    private let settingsWindow = SettingsWindow()
    private var statusItem: NSStatusItem!
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(Settings.shared.showDockIcon ? .regular : .accessory)
        panelController = PanelController()
        hoverMonitor = HoverMonitor(controller: panelController)
        hotKey = HotKey { [weak self] in self?.panelController.toggle() }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button { button.title = "H"; if #available(macOS 11.0, *) { button.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "Hollow") } }
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Ouvrir / masquer", action: #selector(togglePanel), keyEquivalent: "o"))
        menu.addItem(NSMenuItem(title: "Réglages…", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quitter Hollow", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.items.forEach { $0.target = self }; statusItem.menu = menu
        installMainMenu()
    }
    private func installMainMenu() {
        let main = NSMenu()
        let appRoot = NSMenuItem(); main.addItem(appRoot); let app = NSMenu(); appRoot.submenu = app
        let settings = NSMenuItem(title: "Réglages…", action: #selector(openSettings), keyEquivalent: ","); settings.target = self; app.addItem(settings)
        app.addItem(NSMenuItem.separator()); let quit = NSMenuItem(title: "Quitter Hollow", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"); app.addItem(quit)
        let editRoot = NSMenuItem(); main.addItem(editRoot); let edit = NSMenu(title: "Édition"); editRoot.submenu = edit
        for (title,key,action) in [("Couper","x",#selector(NSText.cut(_:))),("Copier","c",#selector(NSText.copy(_:))),("Coller","v",#selector(NSText.paste(_:))),("Tout sélectionner","a",#selector(NSText.selectAll(_:)))] { let item = NSMenuItem(title: title, action: action, keyEquivalent: key); edit.addItem(item) }
        NSApp.mainMenu = main
    }
    @objc private func togglePanel() { panelController.toggle() }
    @objc private func openSettings() { settingsWindow.show() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
