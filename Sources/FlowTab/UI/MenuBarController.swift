import AppKit

protocol MenuBarControllerDelegate: AnyObject {
    func menuBarDidToggle(enabled: Bool)
    func menuBarDidTogglePause(paused: Bool)
    func menuBarDidQuit()
}

final class MenuBarController {
    weak var delegate: MenuBarControllerDelegate?

    private var statusItem: NSStatusItem?
    private var enabledMenuItem: NSMenuItem?
    private var pauseMenuItem: NSMenuItem?
    private var statusMenuItem: NSMenuItem?

    private var isEnabled = true
    private var isPaused = false

    func setup() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "arrow.right.to.line.compact", accessibilityDescription: "FlowTab")
            button.image?.size = NSSize(width: 18, height: 18)
            button.image?.isTemplate = true
        }

        let menu = NSMenu()

        statusMenuItem = NSMenuItem(title: "Status: Active", action: nil, keyEquivalent: "")
        statusMenuItem?.isEnabled = false
        menu.addItem(statusMenuItem!)

        menu.addItem(NSMenuItem.separator())

        enabledMenuItem = NSMenuItem(title: "Disable FlowTab", action: #selector(toggleEnabled), keyEquivalent: "")
        enabledMenuItem?.target = self
        menu.addItem(enabledMenuItem!)

        pauseMenuItem = NSMenuItem(title: "Pause (Privacy)", action: #selector(togglePause), keyEquivalent: "")
        pauseMenuItem?.target = self
        menu.addItem(pauseMenuItem!)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit FlowTab", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    func updateStatus(_ status: String) {
        statusMenuItem?.title = "Status: \(status)"
    }

    func setIconPaused(_ paused: Bool) {
        if let button = statusItem?.button {
            let symbolName = paused ? "pause.circle" : "arrow.right.to.line.compact"
            button.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "FlowTab")
            button.image?.size = NSSize(width: 18, height: 18)
            button.image?.isTemplate = true
        }
    }

    @objc private func toggleEnabled() {
        isEnabled.toggle()
        enabledMenuItem?.title = isEnabled ? "Disable FlowTab" : "Enable FlowTab"
        updateStatus(isEnabled ? "Active" : "Disabled")
        delegate?.menuBarDidToggle(enabled: isEnabled)
    }

    @objc private func togglePause() {
        isPaused.toggle()
        pauseMenuItem?.title = isPaused ? "Resume" : "Pause (Privacy)"
        updateStatus(isPaused ? "Paused" : "Active")
        setIconPaused(isPaused)
        delegate?.menuBarDidTogglePause(paused: isPaused)
    }

    @objc private func quit() {
        delegate?.menuBarDidQuit()
    }
}
