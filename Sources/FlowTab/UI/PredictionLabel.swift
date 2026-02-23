import AppKit

/// Bottom-right overlay that shows live pipeline status and final predictions.
final class PredictionLabel: NSWindow {
    private let iconLabel = NSTextField(labelWithString: "")
    private let label = NSTextField(labelWithString: "")
    private let tabHint = NSTextField(labelWithString: "")
    private let containerView = NSView()
    private let padding: CGFloat = 20

    private var isPrediction = false
    private var dotTimer: Timer?
    private var dotCount = 0
    private var currentStatusBase = ""

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 36),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )

        self.level = .floating
        self.isOpaque = false
        self.backgroundColor = .clear
        self.ignoresMouseEvents = true
        self.hasShadow = true
        self.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        setupViews()
    }

    private func setupViews() {
        containerView.wantsLayer = true
        containerView.layer?.cornerRadius = 10
        containerView.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.78).cgColor

        iconLabel.font = NSFont.systemFont(ofSize: 13)
        iconLabel.textColor = NSColor.white.withAlphaComponent(0.6)
        iconLabel.backgroundColor = .clear
        iconLabel.isBezeled = false
        iconLabel.isEditable = false

        label.font = NSFont.monospacedSystemFont(ofSize: 12.5, weight: .regular)
        label.textColor = NSColor.white.withAlphaComponent(0.9)
        label.backgroundColor = .clear
        label.isBezeled = false
        label.isEditable = false
        label.lineBreakMode = .byTruncatingTail

        tabHint.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        tabHint.textColor = NSColor.white.withAlphaComponent(0.45)
        tabHint.backgroundColor = .clear
        tabHint.isBezeled = false
        tabHint.isEditable = false

        containerView.addSubview(iconLabel)
        containerView.addSubview(label)
        containerView.addSubview(tabHint)
        contentView = containerView
    }

    // MARK: - Status Updates (live pipeline steps)

    func showStatus(step: PipelineStep) {
        stopDotAnimation()
        isPrediction = false

        iconLabel.textColor = step.color
        iconLabel.stringValue = step.icon
        currentStatusBase = step.text
        label.stringValue = step.text
        label.textColor = NSColor.white.withAlphaComponent(0.7)
        label.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        tabHint.stringValue = ""

        layout()
        orderFront(nil)

        if step.animated {
            startDotAnimation()
        }
    }

    // MARK: - Prediction Display

    func showPrediction(text: String) {
        stopDotAnimation()
        isPrediction = true

        iconLabel.textColor = NSColor.systemGreen.withAlphaComponent(0.9)
        iconLabel.stringValue = "\u{25CF}" // filled circle
        label.stringValue = text
        label.textColor = NSColor.white.withAlphaComponent(0.95)
        label.font = NSFont.monospacedSystemFont(ofSize: 12.5, weight: .medium)
        tabHint.stringValue = "  \u{21E5} Tab"
        tabHint.sizeToFit()

        layout()
        orderFront(nil)
    }

    func hide() {
        stopDotAnimation()
        orderOut(nil)
    }

    // MARK: - Dot Animation

    private func startDotAnimation() {
        dotCount = 0
        dotTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.dotCount = (self.dotCount + 1) % 4
            let dots = String(repeating: ".", count: self.dotCount)
            self.label.stringValue = self.currentStatusBase + dots
            self.layout()
        }
    }

    private func stopDotAnimation() {
        dotTimer?.invalidate()
        dotTimer = nil
    }

    // MARK: - Layout

    private func layout() {
        iconLabel.sizeToFit()
        label.sizeToFit()
        tabHint.sizeToFit()

        let insetX: CGFloat = 12
        let spacing: CGFloat = 6
        let height: CGFloat = 36

        let totalWidth = insetX + iconLabel.frame.width + spacing + label.frame.width + tabHint.frame.width + insetX
        let clampedWidth = max(totalWidth, 140)

        iconLabel.frame = NSRect(
            x: insetX,
            y: (height - iconLabel.frame.height) / 2,
            width: iconLabel.frame.width,
            height: iconLabel.frame.height
        )
        label.frame = NSRect(
            x: iconLabel.frame.maxX + spacing,
            y: (height - label.frame.height) / 2,
            width: label.frame.width,
            height: label.frame.height
        )
        tabHint.frame = NSRect(
            x: label.frame.maxX,
            y: (height - tabHint.frame.height) / 2,
            width: tabHint.frame.width,
            height: tabHint.frame.height
        )

        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let windowFrame = NSRect(
            x: screenFrame.maxX - clampedWidth - padding,
            y: screenFrame.origin.y + padding,
            width: clampedWidth,
            height: height
        )

        setFrame(windowFrame, display: true)
        containerView.frame = NSRect(x: 0, y: 0, width: clampedWidth, height: height)
    }
}

// MARK: - Pipeline Steps

enum PipelineStep {
    case idle
    case capturing
    case analyzing
    case predicting
    case ready(String)
    case error(String)

    var icon: String {
        switch self {
        case .idle:       return "\u{25CB}" // empty circle
        case .capturing:  return "\u{25D4}" // circle with upper right quadrant
        case .analyzing:  return "\u{25D0}" // circle left half
        case .predicting: return "\u{25D1}" // circle right half
        case .ready:      return "\u{25CF}" // filled circle
        case .error:      return "\u{25CB}" // empty circle
        }
    }

    var text: String {
        switch self {
        case .idle:              return "Watching"
        case .capturing:         return "Capturing screen"
        case .analyzing:         return "Analyzing"
        case .predicting:        return "Predicting next action"
        case .ready(let action): return action
        case .error(let msg):    return msg
        }
    }

    var color: NSColor {
        switch self {
        case .idle:       return .white.withAlphaComponent(0.4)
        case .capturing:  return .systemYellow.withAlphaComponent(0.8)
        case .analyzing:  return .systemBlue.withAlphaComponent(0.8)
        case .predicting: return .systemPurple.withAlphaComponent(0.8)
        case .ready:      return .systemGreen.withAlphaComponent(0.9)
        case .error:      return .systemRed.withAlphaComponent(0.7)
        }
    }

    var animated: Bool {
        switch self {
        case .capturing, .analyzing, .predicting: return true
        default: return false
        }
    }
}
