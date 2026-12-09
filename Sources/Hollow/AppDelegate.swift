import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var panelController: PanelController!
    private var hoverMonitor: HoverMonitor!
    private var hotKey: HotKey!
    private let settingsWindow = SettingsWindow()
    private var statusItem: NSStatusItem?
    private var settingsObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyLaunchSettings()
        panelController = PanelController()
        panelController.browser.settingsPresentationHandler = { [weak self] in self?.settingsWindow.isVisible ?? false }
        panelController.settingsVisibilityHandler = { [weak self] in self?.settingsWindow.isVisible ?? false }
        settingsWindow.onClose = { [weak self] in self?.applyActivationPolicy() }
        hoverMonitor = HoverMonitor(controller: panelController)
        hotKey = HotKey { [weak self] in self?.panelController.toggle() }
        settingsObserver = NotificationCenter.default.addObserver(forName: .hollowSettingsChanged, object: nil, queue: .main) { [weak self] _ in self?.applyLaunchSettings() }
        NotificationCenter.default.addObserver(self, selector: #selector(openSettingsNotification(_:)), name: .hollowOpenSettings, object: nil)
        installMainMenu()
        updateStatusItem()
    }
    private func applyActivationPolicy() {
        NSApp.setActivationPolicy(Settings.shared.showDockIcon || settingsWindow.isVisible ? .regular : .accessory)
    }
    private func applyLaunchSettings() {
        applyActivationPolicy()
        if #available(macOS 13.0, *) {
            do {
                if Settings.shared.launchAtLogin {
                    if SMAppService.mainApp.status != .enabled { try SMAppService.mainApp.register() }
                } else if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            } catch { NSLog("Hollow could not update login item: %@", String(describing: error)) }
        }
        updateStatusItem()
    }
    private func updateStatusItem() {
        if Settings.shared.showMenuBarIcon {
            if statusItem == nil { statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength) }
            if let button = statusItem?.button {
                button.title = "H"
                if #available(macOS 11.0, *) { button.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "Hollow") }
            }
            let menu = NSMenu()
            menu.addItem(NSMenuItem(title: "Open / Hide", action: #selector(togglePanel), keyEquivalent: "o"))
            menu.addItem(NSMenuItem(title: "Settings…", action: #selector(openSettings(_:)), keyEquivalent: ","))
            menu.addItem(NSMenuItem.separator())
            let quit = NSMenuItem(title: "Quit Hollow", action: #selector(terminateApp(_:)), keyEquivalent: "q")
            menu.addItem(quit)
            menu.items.forEach { $0.target = self }
            statusItem?.menu = menu
        } else if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }
    private func installMainMenu() {
        let main = NSMenu()
        let appRoot = NSMenuItem(); appRoot.title = "Hollow"; main.addItem(appRoot)
        let app = NSMenu(); appRoot.submenu = app
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings(_:)), keyEquivalent: ",")
        settings.target = self; app.addItem(settings)
        app.addItem(NSMenuItem.separator())
        let quit = NSMenuItem(title: "Quit Hollow", action: #selector(terminateApp(_:)), keyEquivalent: "q")
        quit.target = self; app.addItem(quit)
        let editRoot = NSMenuItem(); main.addItem(editRoot)
        let edit = NSMenu(title: "Edit"); editRoot.submenu = edit
        for (title, key, action) in [("Cut", "x", #selector(NSText.cut(_:))), ("Copy", "c", #selector(NSText.copy(_:))), ("Paste", "v", #selector(NSText.paste(_:))), ("Select All", "a", #selector(NSText.selectAll(_:)))] {
            edit.addItem(NSMenuItem(title: title, action: action, keyEquivalent: key))
        }
        NSApp.mainMenu = main
    }
    @objc private func togglePanel() { panelController.toggle() }
    @objc private func openSettings(_ sender: Any?) {
        panelController.close { [weak self] in self?.settingsWindow.show() }
    }
    @objc private func openSettingsNotification(_ notification: Notification) { openSettings(nil) }
    @objc private func terminateApp(_ sender: Any?) { NSApp.terminate(nil) }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply { .terminateNow }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    deinit { if let settingsObserver { NotificationCenter.default.removeObserver(settingsObserver) } }
}
