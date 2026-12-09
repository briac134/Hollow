import AppKit

final class HoverMonitor {
    private let controller: PanelController
    private var global: Any?
    private var local: Any?
    private var timer: Timer?
    init(controller: PanelController) {
        self.controller = controller
        global = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak controller] event in controller?.hover(NSEvent.mouseLocation) }
        local = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak controller] event in controller?.hover(NSEvent.mouseLocation); return event }
        timer = Timer.scheduledTimer(withTimeInterval: 0.18, repeats: true) { [weak controller] _ in controller?.hover(NSEvent.mouseLocation) }
    }
    deinit { if let global { NSEvent.removeMonitor(global) }; if let local { NSEvent.removeMonitor(local) }; timer?.invalidate() }
}
