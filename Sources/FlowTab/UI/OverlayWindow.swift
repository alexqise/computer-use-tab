import AppKit
import CoreGraphics

/// Transparent fullscreen window that draws a subtle highlight around the predicted action target.
final class OverlayWindow: NSWindow {
    private let highlightView = HighlightView()

    init() {
        let screen = NSScreen.main ?? NSScreen.screens[0]
        super.init(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )

        self.level = .floating
        self.isOpaque = false
        self.backgroundColor = .clear
        self.ignoresMouseEvents = true
        self.hasShadow = false
        self.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        self.contentView = highlightView
        highlightView.frame = screen.frame
    }

    func showHighlight(at screenPoint: CGPoint, size: CGSize = CGSize(width: 44, height: 44)) {
        // Convert screen coordinates to window-local coordinates
        let localPoint = CGPoint(
            x: screenPoint.x - frame.origin.x,
            y: screenPoint.y - frame.origin.y
        )
        highlightView.highlightRect = CGRect(
            x: localPoint.x - size.width / 2,
            y: localPoint.y - size.height / 2,
            width: size.width,
            height: size.height
        )
        highlightView.needsDisplay = true
        orderFront(nil)
    }

    func hideHighlight() {
        highlightView.highlightRect = nil
        highlightView.needsDisplay = true
        orderOut(nil)
    }
}

private final class HighlightView: NSView {
    var highlightRect: CGRect?

    override func draw(_ dirtyRect: NSRect) {
        guard let rect = highlightRect else { return }

        let path = NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6)
        path.lineWidth = 2.0

        // Subtle blue border
        NSColor.systemBlue.withAlphaComponent(0.4).setStroke()
        path.stroke()

        // Very subtle fill
        NSColor.systemBlue.withAlphaComponent(0.08).setFill()
        path.fill()
    }
}
