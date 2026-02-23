import Foundation
import AppKit
import CoreGraphics

struct PermissionsChecker {

    static func hasScreenRecordingPermission() -> Bool {
        let stream = CGDisplayStream(
            dispatchQueueDisplay: CGMainDisplayID(),
            outputWidth: 1, outputHeight: 1,
            pixelFormat: Int32(kCVPixelFormatType_32BGRA),
            properties: nil,
            queue: .main,
            handler: { _, _, _, _ in }
        )
        return stream != nil
    }

    static func hasAccessibilityPermission() -> Bool {
        AXIsProcessTrusted()
    }

    static func checkAndPrompt() -> Bool {
        var allGranted = true

        if !hasAccessibilityPermission() {
            allGranted = false
            showAlert(
                title: "Accessibility Permission Required",
                message: "FlowTab needs Accessibility access to monitor keyboard/mouse events and simulate actions.\n\nGo to System Settings → Privacy & Security → Accessibility and enable FlowTab.",
                settingsPane: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
            )
        }

        if !hasScreenRecordingPermission() {
            allGranted = false
            showAlert(
                title: "Screen Recording Permission Required",
                message: "FlowTab needs Screen Recording access to capture screenshots for analysis.\n\nGo to System Settings → Privacy & Security → Screen Recording and enable FlowTab.",
                settingsPane: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
            )
        }

        return allGranted
    }

    private static func showAlert(title: String, message: String, settingsPane: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Later")

        if alert.runModal() == .alertFirstButtonReturn {
            if let url = URL(string: settingsPane) {
                NSWorkspace.shared.open(url)
            }
        }
    }
}
