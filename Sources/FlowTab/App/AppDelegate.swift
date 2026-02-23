import AppKit
import CoreGraphics

final class AppDelegate: NSObject, NSApplicationDelegate, PipelineCoordinatorDelegate, MenuBarControllerDelegate {

    private var pipeline: PipelineCoordinator!
    private let menuBar = MenuBarController()
    private let overlayWindow = OverlayWindow()
    private let predictionLabel = PredictionLabel()
    private var hotkeyTap: CFMachPort?
    private var hotkeyRunLoopSource: CFRunLoopSource?

    func applicationDidFinishLaunching(_ notification: Notification) {
        print("[FlowTab] App launching...")

        // Check for API key
        let envKey = ProcessInfo.processInfo.environment["DEDALUS_API_KEY"]
        print("[FlowTab] API key from env: \(envKey != nil ? "found (\(envKey!.prefix(8))...)" : "NOT FOUND")")
        guard let apiKey = envKey, !apiKey.isEmpty else {
            let alert = NSAlert()
            alert.messageText = "API Key Missing"
            alert.informativeText = "Set the DEDALUS_API_KEY environment variable before launching FlowTab."
            alert.alertStyle = .critical
            alert.addButton(withTitle: "Quit")
            alert.runModal()
            NSApp.terminate(nil)
            return
        }

        // Check permissions
        let hasPermissions = PermissionsChecker.checkAndPrompt()
        if !hasPermissions {
            print("[FlowTab] Missing permissions. Some features may not work until permissions are granted.")
        }

        // Initialize AI client and pipeline
        let client = DedalusClient(apiKey: apiKey)
        pipeline = PipelineCoordinator(client: client)
        pipeline.delegate = self

        // Setup menu bar
        menuBar.delegate = self
        menuBar.setup()

        // Setup global hotkey for Tab interception
        setupHotkeyTap()

        // Start the pipeline
        pipeline.start()
        menuBar.updateStatus("Active")

        print("[FlowTab] ============================")
        print("[FlowTab] FlowTab started successfully")
        print("[FlowTab] Menu bar icon should be visible")
        print("[FlowTab] Waiting for 1.5s idle to trigger analysis...")
        print("[FlowTab] ============================")
        fflush(stdout)
    }

    func applicationWillTerminate(_ notification: Notification) {
        pipeline?.stop()
        removeHotkeyTap()
    }

    // MARK: - Global Tab Hotkey

    private func setupHotkeyTap() {
        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue)

        let callback: CGEventTapCallBack = { proxy, type, event, refcon in
            guard let refcon = refcon else { return Unmanaged.passRetained(event) }
            let appDelegate = Unmanaged<AppDelegate>.fromOpaque(refcon).takeUnretainedValue()

            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let tap = appDelegate.hotkeyTap {
                    CGEvent.tapEnable(tap: tap, enable: true)
                }
                return Unmanaged.passRetained(event)
            }

            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)

            // Tab key = keycode 48
            if keyCode == 48 && appDelegate.pipeline.isOverlayVisible {
                // Accept the prediction, suppress the Tab event
                DispatchQueue.main.async {
                    appDelegate.pipeline.acceptPrediction()
                }
                return nil // Suppress the event
            }

            return Unmanaged.passRetained(event)
        }

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        hotkeyTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap, // Active tap so we can suppress events
            eventsOfInterest: eventMask,
            callback: callback,
            userInfo: selfPtr
        )

        guard let tap = hotkeyTap else {
            print("[FlowTab] ERROR: Failed to create hotkey tap (needs Accessibility permission)")
            return
        }

        print("[FlowTab] Hotkey tap created successfully")
        hotkeyRunLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        if let source = hotkeyRunLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func removeHotkeyTap() {
        if let source = hotkeyRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
            hotkeyRunLoopSource = nil
        }
        hotkeyTap = nil
    }

    // MARK: - PipelineCoordinatorDelegate

    func pipelineDidUpdateStep(_ step: PipelineStep) {
        predictionLabel.showStatus(step: step)
    }

    func pipelineDidPredict(action: PredictedAction, screenPoint: CGPoint) {
        predictionLabel.showPrediction(text: action.displayLabel)
        overlayWindow.showHighlight(at: screenPoint)
        menuBar.updateStatus("Prediction shown")
    }

    func pipelineDidDismiss() {
        predictionLabel.showStatus(step: .idle)
        overlayWindow.hideHighlight()
        menuBar.updateStatus("Active")
    }

    func pipelineDidFail(error: Error) {
        print("[FlowTab] Pipeline error: \(error.localizedDescription)")
        predictionLabel.showStatus(step: .error("Error — retrying"))
        // Auto-clear error after 2s
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.predictionLabel.showStatus(step: .idle)
        }
    }

    // MARK: - MenuBarControllerDelegate

    func menuBarDidToggle(enabled: Bool) {
        if enabled {
            pipeline.resume()
        } else {
            pipeline.stop()
            predictionLabel.hide()
            overlayWindow.hideHighlight()
        }
    }

    func menuBarDidTogglePause(paused: Bool) {
        if paused {
            pipeline.pause()
            predictionLabel.hide()
            overlayWindow.hideHighlight()
        } else {
            pipeline.resume()
        }
    }

    func menuBarDidQuit() {
        NSApp.terminate(nil)
    }
}
