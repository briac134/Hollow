import AppKit
import Foundation

final class Settings {
    static let shared = Settings()
    private let defaults = UserDefaults.standard
    private init() {}
    var showDockIcon: Bool { get { defaults.object(forKey: "showDockIcon") as? Bool ?? false } set { defaults.set(newValue, forKey: "showDockIcon"); changed() } }
    var hoverEnabled: Bool { get { defaults.object(forKey: "hoverEnabled") as? Bool ?? true } set { defaults.set(newValue, forKey: "hoverEnabled"); changed() } }
    var idleBar: Bool { get { defaults.object(forKey: "idleBar") as? Bool ?? true } set { defaults.set(newValue, forKey: "idleBar"); changed() } }
    var hotkeyEnabled: Bool { get { defaults.object(forKey: "hotkeyEnabled") as? Bool ?? true } set { defaults.set(newValue, forKey: "hotkeyEnabled"); changed() } }
    var tabsEnabled: Bool { get { defaults.object(forKey: "tabsEnabled") as? Bool ?? false } set { defaults.set(newValue, forKey: "tabsEnabled"); changed() } }
    var clickToPin: Bool { get { defaults.object(forKey: "clickToPin") as? Bool ?? true } set { defaults.set(newValue, forKey: "clickToPin"); changed() } }
    var hoverDelay: Double { get { defaults.object(forKey: "hoverDelay") as? Double ?? 0.15 } set { defaults.set(newValue, forKey: "hoverDelay"); changed() } }
    var tolerance: Double { get { defaults.object(forKey: "tolerance") as? Double ?? 16 } set { defaults.set(newValue, forKey: "tolerance"); changed() } }
    var panelWidth: Double { get { defaults.object(forKey: "panelWidth") as? Double ?? 680 } set { defaults.set(newValue, forKey: "panelWidth"); changed() } }
    var panelHeight: Double { get { defaults.object(forKey: "panelHeight") as? Double ?? 440 } set { defaults.set(newValue, forKey: "panelHeight"); changed() } }
    var cornerRadius: Double { get { defaults.object(forKey: "cornerRadius") as? Double ?? 22 } set { defaults.set(newValue, forKey: "cornerRadius"); changed() } }
    var searchEngine: String { get { defaults.string(forKey: "searchEngine") ?? "Google" } set { defaults.set(newValue, forKey: "searchEngine"); changed() } }
    var homePage: String { get { defaults.string(forKey: "homePage") ?? "about:blank" } set { defaults.set(newValue, forKey: "homePage"); changed() } }
    var javaScript: Bool { get { defaults.object(forKey: "javaScript") as? Bool ?? true } set { defaults.set(newValue, forKey: "javaScript"); changed() } }
    private func changed() { NotificationCenter.default.post(name: .hollowSettingsChanged, object: self) }
}
extension Notification.Name { static let hollowSettingsChanged = Notification.Name("HollowSettingsChanged") }
