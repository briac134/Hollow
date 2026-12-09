import AppKit
import Carbon

final class HotKey {
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let callback: () -> Void
    init(callback: @escaping () -> Void) {
        self.callback = callback
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return noErr }
            let owner = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue(); owner.callback(); return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
        register()
        NotificationCenter.default.addObserver(self, selector: #selector(changed), name: .hollowSettingsChanged, object: nil)
    }
    @objc private func changed() { if let reference { UnregisterEventHotKey(reference); self.reference = nil }; register() }
    private func register() {
        guard Settings.shared.hotkeyEnabled else { return }
        var id = EventHotKeyID(signature: OSType(0x484F4C4C), id: 1)
        RegisterEventHotKey(UInt32(kVK_Space), UInt32(optionKey), id, GetApplicationEventTarget(), 0, &reference)
    }
    deinit { if let reference { UnregisterEventHotKey(reference) }; if let handler { RemoveEventHandler(handler) } }
}
