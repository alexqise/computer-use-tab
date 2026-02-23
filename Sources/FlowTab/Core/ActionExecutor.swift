import Foundation
import CoreGraphics
import AppKit

final class ActionExecutor {
    /// Execute a predicted action at the given screen coordinates.
    /// Coordinates should already be mapped from screenshot space to screen space.
    func execute(action: PredictedAction, at screenPoint: CGPoint) {
        // CoreGraphics uses a coordinate system where (0,0) is top-left
        // NSScreen uses bottom-left origin, so we need to flip Y
        let flippedY = NSScreen.main.map { $0.frame.height - screenPoint.y } ?? screenPoint.y
        let cgPoint = CGPoint(x: screenPoint.x, y: flippedY)

        switch action.type {
        case .click:
            performClick(at: cgPoint)
        case .doubleClick:
            performDoubleClick(at: cgPoint)
        case .rightClick:
            performRightClick(at: cgPoint)
        }
    }

    private func performClick(at point: CGPoint) {
        let mouseDown = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
        let mouseUp = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)
        mouseDown?.post(tap: .cghidEventTap)
        mouseUp?.post(tap: .cghidEventTap)
    }

    private func performDoubleClick(at point: CGPoint) {
        let mouseDown1 = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
        let mouseUp1 = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)
        let mouseDown2 = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
        let mouseUp2 = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left)

        mouseDown1?.setIntegerValueField(.mouseEventClickState, value: 1)
        mouseUp1?.setIntegerValueField(.mouseEventClickState, value: 1)
        mouseDown2?.setIntegerValueField(.mouseEventClickState, value: 2)
        mouseUp2?.setIntegerValueField(.mouseEventClickState, value: 2)

        mouseDown1?.post(tap: .cghidEventTap)
        mouseUp1?.post(tap: .cghidEventTap)
        mouseDown2?.post(tap: .cghidEventTap)
        mouseUp2?.post(tap: .cghidEventTap)
    }

    private func performRightClick(at point: CGPoint) {
        let mouseDown = CGEvent(mouseEventSource: nil, mouseType: .rightMouseDown, mouseCursorPosition: point, mouseButton: .right)
        let mouseUp = CGEvent(mouseEventSource: nil, mouseType: .rightMouseUp, mouseCursorPosition: point, mouseButton: .right)
        mouseDown?.post(tap: .cghidEventTap)
        mouseUp?.post(tap: .cghidEventTap)
    }
}
