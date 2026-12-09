import AppKit

enum NotchGeometry {
    static func rect(on screen: NSScreen) -> CGRect {
        let frame = screen.frame
        if #available(macOS 12.0, *),
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea,
           !left.isEmpty,
           !right.isEmpty {
            let h = max(screen.safeAreaInsets.top, 32)
            let x1 = left.maxX
            let x2 = right.minX
            if x2 > x1 {
                let ear: CGFloat = 8
                return CGRect(x: x1 - ear, y: frame.maxY - h, width: x2 - x1 + ear * 2, height: h)
            }
        }

        let width: CGFloat = 216
        let height = max(32, screen.safeAreaInsets.top)
        return CGRect(x: frame.midX - width / 2, y: frame.maxY - height, width: width, height: height)
    }
}
