import Foundation
import CoreGraphics
import AppKit

protocol IdleDetectorDelegate: AnyObject {
    func idleDetectorDidTrigger()
    func idleDetectorActivityDetected()
}

final class IdleDetector {
    weak var delegate: IdleDetectorDelegate?

    private let idleTimeout: TimeInterval = 1.5
    private var idleTimer: Timer?
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isRunning = false

    func start() {
        guard !isRunning else { return }
        isRunning = true
        print("[FlowTab] IdleDetector starting...")
        setupEventTap()
        resetIdleTimer()
        print("[FlowTab] IdleDetector started — idle timeout: \(idleTimeout)s")
    }

    func stop() {
        isRunning = false
        idleTimer?.invalidate()
        idleTimer = nil
        removeEventTap()
    }

    func resetIdleTimer() {
        idleTimer?.invalidate()
        guard isRunning else { return }
        idleTimer = Timer.scheduledTimer(withTimeInterval: idleTimeout, repeats: false) { [weak self] _ in
            print("[FlowTab] Idle timer fired")
            self?.delegate?.idleDetectorDidTrigger()
        }
    }

    private func setupEventTap() {
        // Monitor keyboard, mouse clicks, and scroll events
        // Notably: NOT mouse movement (kCGEventMouseMoved)
        let eventMask: CGEventMask = (
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue) |
            (1 << CGEventType.otherMouseDown.rawValue) |
            (1 << CGEventType.scrollWheel.rawValue)
        )

        // Use a static callback that bridges to the instance
        let callback: CGEventTapCallBack = { proxy, type, event, refcon in
            guard let refcon = refcon else { return Unmanaged.passRetained(event) }
            let detector = Unmanaged<IdleDetector>.fromOpaque(refcon).takeUnretainedValue()

            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let tap = detector.eventTap {
                    CGEvent.tapEnable(tap: tap, enable: true)
                }
                return Unmanaged.passRetained(event)
            }

            DispatchQueue.main.async {
                detector.resetIdleTimer()
                detector.delegate?.idleDetectorActivityDetected()
            }

            return Unmanaged.passRetained(event)
        }

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: eventMask,
            callback: callback,
            userInfo: selfPtr
        )

        guard let eventTap = eventTap else {
            print("[FlowTab] ERROR: Failed to create event tap. Accessibility permission may be needed.")
            return
        }

        print("[FlowTab] Event tap created successfully")
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        if let source = runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            print("[FlowTab] Event tap added to main run loop")
        }
        CGEvent.tapEnable(tap: eventTap, enable: true)
    }

    private func removeEventTap() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
            runLoopSource = nil
        }
        eventTap = nil
    }

    deinit {
        stop()
    }
}
