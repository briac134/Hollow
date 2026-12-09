import AppKit

final class HoverMonitor {
    private let controller: PanelController
    private var global: Any?
    private var local: Any?
    private var timer: Timer?
    init(controller: PanelController) {
        self.controller = controller
        global = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak controller] _ in
            let point = NSEvent.mouseLocation
            controller?.hover(point)
            controller?.pointerMoved(point)
        }
        local = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak controller] event in
            let point = NSEvent.mouseLocation
            controller?.hover(point)
            controller?.pointerMoved(point)
            return event
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.18, repeats: true) { [weak controller] _ in
            let point = NSEvent.mouseLocation
            controller?.hover(point)
            controller?.pointerMoved(point)
        }
    }
    deinit { if let global { NSEvent.removeMonitor(global) }; if let local { NSEvent.removeMonitor(local) }; timer?.invalidate() }
}
