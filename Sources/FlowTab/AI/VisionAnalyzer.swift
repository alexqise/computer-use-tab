import Foundation

final class VisionAnalyzer {
    private let client: DedalusClient
    private let model: String
    private let parser = XMLActionParser()

    init(client: DedalusClient, model: String = "gpt-4o-mini") {
        self.client = client
        self.model = model
    }

    func analyze(screenshotBase64: String, frontmostApp: String) async throws -> [PredictedAction] {
        let systemPrompt = """
        You are a screen analysis agent. You look at a screenshot of a macOS desktop and identify the top 5-10 most contextually relevant actions the user might take next.

        The user is currently in: \(frontmostApp)

        Rules:
        - Only identify actions that are clearly visible and interactable on screen
        - Focus on the most likely/relevant actions given the current app and screen state
        - Coordinates (x, y) must be in pixels relative to the screenshot dimensions (1920x1080 scale)
        - Place coordinates at the CENTER of the target element
        - Supported action types: click, double_click, right_click
        - Do NOT suggest typing, scrolling, or keyboard shortcuts
        - For text fields, suggest clicking to focus them, not typing in them

        Respond ONLY with XML in this exact format, no other text:
        <actions>
          <action type="click" x="450" y="320" confidence="0.9">Description of what this click does</action>
        </actions>
        """

        let messages: [DedalusClient.ChatMessage] = [
            .system(systemPrompt),
            .userWithImage(
                text: "Analyze this screenshot and identify the top 5-10 most likely next actions.",
                imageBase64: screenshotBase64
            )
        ]

        let response = try await client.chatCompletion(model: model, messages: messages, maxTokens: 1024)
        print("[FlowTab] Vision raw response:\n\(response)")
        let actions = parser.parse(xml: response)
        print("[FlowTab] Parsed \(actions.count) actions from XML")
        return actions
    }
}
