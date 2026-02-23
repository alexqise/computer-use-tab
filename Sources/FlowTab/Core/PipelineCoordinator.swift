import Foundation
import AppKit

protocol PipelineCoordinatorDelegate: AnyObject {
    func pipelineDidUpdateStep(_ step: PipelineStep)
    func pipelineDidPredict(action: PredictedAction, screenPoint: CGPoint)
    func pipelineDidDismiss()
    func pipelineDidFail(error: Error)
}

final class PipelineCoordinator: IdleDetectorDelegate {
    weak var delegate: PipelineCoordinatorDelegate?

    let idleDetector = IdleDetector()
    let screenCapture = ScreenCapture()
    let actionExecutor = ActionExecutor()
    let actionHistory = ActionHistory()

    private let visionAnalyzer: VisionAnalyzer
    private let actionPredictor: ActionPredictor
    private var coordinateMapper: CoordinateMapper?

    private var currentPrediction: PredictedAction?
    private var currentScreenPoint: CGPoint?
    private var isAnalyzing = false
    private var isPaused = false
    private var currentTask: Task<Void, Never>?

    var isOverlayVisible: Bool {
        currentPrediction != nil
    }

    init(client: DedalusClient, visionModel: String = "gpt-4o-mini", predictorModel: String = "gemini-2.0-flash") {
        self.visionAnalyzer = VisionAnalyzer(client: client, model: visionModel)
        self.actionPredictor = ActionPredictor(client: client, model: predictorModel)
        idleDetector.delegate = self
    }

    func start() {
        guard !isPaused else { return }
        idleDetector.start()
        DispatchQueue.main.async {
            self.delegate?.pipelineDidUpdateStep(.idle)
        }
    }

    func stop() {
        idleDetector.stop()
        cancelAnalysis()
        dismissPrediction()
    }

    func pause() {
        isPaused = true
        stop()
    }

    func resume() {
        isPaused = false
        start()
    }

    var paused: Bool { isPaused }

    func acceptPrediction() {
        guard let action = currentPrediction, let screenPoint = currentScreenPoint else { return }
        let appName = screenCapture.frontmostAppName()

        dismissPrediction()
        actionExecutor.execute(action: action, at: screenPoint)
        actionHistory.record(action: action, appName: appName)
        idleDetector.resetIdleTimer()
    }

    func dismissPrediction() {
        currentPrediction = nil
        currentScreenPoint = nil
        delegate?.pipelineDidDismiss()
    }

    // MARK: - IdleDetectorDelegate

    func idleDetectorDidTrigger() {
        guard !isPaused, !isAnalyzing else {
            print("[FlowTab] Idle trigger skipped (paused=\(isPaused), analyzing=\(isAnalyzing))")
            return
        }
        print("[FlowTab] Idle triggered — starting pipeline")
        runPipeline()
    }

    func idleDetectorActivityDetected() {
        if isOverlayVisible {
            print("[FlowTab] Activity detected — dismissing overlay")
            dismissPrediction()
        }
        cancelAnalysis()
    }

    // MARK: - Pipeline

    private func showStep(_ step: PipelineStep) {
        DispatchQueue.main.async {
            self.delegate?.pipelineDidUpdateStep(step)
        }
    }

    private func runPipeline() {
        isAnalyzing = true

        currentTask = Task { [weak self] in
            guard let self = self else { return }

            do {
                // Step 1: Capture screenshot
                self.showStep(.capturing)
                print("[FlowTab] Step 1: Capturing screenshot...")
                guard let capture = self.screenCapture.capture() else {
                    print("[FlowTab] Screenshot capture failed")
                    self.showStep(.error("Capture failed"))
                    self.isAnalyzing = false
                    return
                }
                let appName = self.screenCapture.frontmostAppName()
                let mapper = CoordinateMapper(captureSize: capture.captureSize, screenBounds: capture.screenBounds)
                self.coordinateMapper = mapper
                print("[FlowTab] Screenshot captured (\(Int(capture.captureSize.width))x\(Int(capture.captureSize.height))), app=\(appName)")

                if Task.isCancelled { self.isAnalyzing = false; return }

                // Step 2: Vision analysis
                self.showStep(.analyzing)
                print("[FlowTab] Step 2: Calling vision analyzer...")
                let candidates = try await self.visionAnalyzer.analyze(
                    screenshotBase64: capture.base64JPEG,
                    frontmostApp: appName
                )

                if Task.isCancelled { self.isAnalyzing = false; return }

                print("[FlowTab] Vision returned \(candidates.count) candidates")
                for (i, c) in candidates.enumerated() {
                    print("[FlowTab]   \(i+1). [\(c.type.rawValue)] \(c.description) at (\(Int(c.x)),\(Int(c.y))) conf=\(c.confidence)")
                }

                guard !candidates.isEmpty else {
                    print("[FlowTab] No candidates — skipping prediction")
                    self.showStep(.idle)
                    self.isAnalyzing = false
                    return
                }

                // Step 3: Predict most likely action
                self.showStep(.predicting)
                print("[FlowTab] Step 3: Calling action predictor...")
                let predicted = try await self.actionPredictor.predict(
                    candidates: candidates,
                    history: self.actionHistory,
                    frontmostApp: appName
                )

                if Task.isCancelled { self.isAnalyzing = false; return }

                guard let action = predicted else {
                    print("[FlowTab] Predictor returned no action")
                    self.showStep(.idle)
                    self.isAnalyzing = false
                    return
                }

                // Step 4: Map coordinates and show prediction
                let screenPoint = mapper.screenshotToScreen(action.screenPoint)
                print("[FlowTab] Step 4: Showing prediction — \(action.displayLabel) at screen(\(Int(screenPoint.x)),\(Int(screenPoint.y)))")

                await MainActor.run {
                    self.currentPrediction = action
                    self.currentScreenPoint = screenPoint
                    self.delegate?.pipelineDidPredict(action: action, screenPoint: screenPoint)
                }

            } catch {
                if !Task.isCancelled {
                    print("[FlowTab] Pipeline error: \(error)")
                    self.showStep(.error("Error — retrying"))
                    await MainActor.run {
                        self.delegate?.pipelineDidFail(error: error)
                    }
                }
            }

            self.isAnalyzing = false
        }
    }

    private func cancelAnalysis() {
        currentTask?.cancel()
        currentTask = nil
        isAnalyzing = false
    }
}
