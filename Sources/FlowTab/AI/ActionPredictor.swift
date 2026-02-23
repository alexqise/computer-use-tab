import Foundation

final class ActionPredictor {
    private let client: DedalusClient
    private let model: String

    init(client: DedalusClient, model: String = "gemini-2.0-flash") {
        self.client = client
        self.model = model
    }

    func predict(candidates: [PredictedAction], history: ActionHistory, frontmostApp: String) async throws -> PredictedAction? {
        guard !candidates.isEmpty else { return nil }
        if candidates.count == 1 { return candidates[0] }

        let candidateList = candidates.enumerated().map { (i, action) in
            "  \(i + 1). [\(action.type.rawValue)] \(action.description) (confidence: \(String(format: "%.2f", action.confidence)))"
        }.joined(separator: "\n")

        let historyContext = history.weightedSummary()

        let systemPrompt = """
        You are an action prediction agent. Given a list of possible actions on screen and the user's recent action history, pick the single most likely next action the user will take.

        Current application: \(frontmostApp)

        \(historyContext)

        Consider:
        - What workflow is the user likely in the middle of?
        - Which action logically follows from their recent actions?
        - The current application context
        - Action confidence scores from the vision analyzer

        Respond with ONLY the number (1-indexed) of the most likely action. Nothing else. Just the number.
        """

        let userMessage = "Candidate actions:\n\(candidateList)\n\nWhich action is most likely next? Respond with just the number."

        let messages: [DedalusClient.ChatMessage] = [
            .system(systemPrompt),
            .user(userMessage)
        ]

        let response = try await client.chatCompletion(model: model, messages: messages, maxTokens: 16)
        let trimmed = response.trimmingCharacters(in: .whitespacesAndNewlines)

        // Extract the first number from the response
        guard let index = extractNumber(from: trimmed),
              index >= 1, index <= candidates.count else {
            // Fallback: return highest-confidence action
            return candidates.max(by: { $0.confidence < $1.confidence })
        }

        return candidates[index - 1]
    }

    private func extractNumber(from text: String) -> Int? {
        let digits = text.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        return Int(digits)
    }
}
