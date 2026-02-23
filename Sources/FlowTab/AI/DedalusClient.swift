import Foundation

final class DedalusClient {
    private let baseURL = "https://api.dedaluslabs.ai"
    private let apiKey: String
    private let session: URLSession

    init(apiKey: String) {
        self.apiKey = apiKey
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        self.session = URLSession(configuration: config)
    }

    struct ChatMessage {
        enum ContentPart {
            case text(String)
            case imageBase64(String, mimeType: String)
        }
        let role: String
        let content: [ContentPart]

        static func system(_ text: String) -> ChatMessage {
            ChatMessage(role: "system", content: [.text(text)])
        }

        static func user(_ text: String) -> ChatMessage {
            ChatMessage(role: "user", content: [.text(text)])
        }

        static func userWithImage(text: String, imageBase64: String, mimeType: String = "image/jpeg") -> ChatMessage {
            ChatMessage(role: "user", content: [
                .imageBase64(imageBase64, mimeType: mimeType),
                .text(text),
            ])
        }
    }

    func chatCompletion(model: String, messages: [ChatMessage], maxTokens: Int = 1024) async throws -> String {
        let url = URL(string: "\(baseURL)/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = buildRequestBody(model: model, messages: messages, maxTokens: maxTokens)
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw DedalusError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            let errorBody = String(data: data, encoding: .utf8) ?? "unknown"
            throw DedalusError.apiError(statusCode: httpResponse.statusCode, body: errorBody)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let firstChoice = choices.first,
              let message = firstChoice["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw DedalusError.malformedResponse
        }

        return content
    }

    private func buildRequestBody(model: String, messages: [ChatMessage], maxTokens: Int) -> [String: Any] {
        let messageDicts: [[String: Any]] = messages.map { msg in
            let contentArray: [[String: Any]] = msg.content.map { part in
                switch part {
                case .text(let text):
                    return ["type": "text", "text": text]
                case .imageBase64(let base64, let mimeType):
                    return [
                        "type": "image_url",
                        "image_url": [
                            "url": "data:\(mimeType);base64,\(base64)"
                        ]
                    ]
                }
            }
            return ["role": msg.role, "content": contentArray]
        }

        return [
            "model": model,
            "messages": messageDicts,
            "max_tokens": maxTokens
        ]
    }
}

enum DedalusError: Error, LocalizedError {
    case invalidResponse
    case apiError(statusCode: Int, body: String)
    case malformedResponse
    case missingAPIKey

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Invalid response from Dedalus API"
        case .apiError(let code, let body): return "Dedalus API error \(code): \(body)"
        case .malformedResponse: return "Malformed response from Dedalus API"
        case .missingAPIKey: return "DEDALUS_API_KEY environment variable not set"
        }
    }
}
