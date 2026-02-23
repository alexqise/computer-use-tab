import Foundation

final class XMLActionParser: NSObject, XMLParserDelegate {
    private var actions: [PredictedAction] = []
    private var currentElement = ""
    private var currentText = ""
    private var currentAttributes: [String: String] = [:]
    private var parsingError: Error?

    func parse(xml rawResponse: String) -> [PredictedAction] {
        actions = []
        parsingError = nil

        // Extract XML from response — models often wrap in ```xml ... ``` or add preamble text
        let cleaned = extractXML(from: rawResponse)
        print("[FlowTab] XMLParser cleaned input: \(cleaned.prefix(300))...")

        guard let data = cleaned.data(using: .utf8) else {
            print("[FlowTab] XMLParser: failed to convert to UTF-8 data")
            return []
        }

        let parser = XMLParser(data: data)
        parser.delegate = self
        let success = parser.parse()

        if !success, let error = parsingError ?? parser.parserError {
            print("[FlowTab] XMLParser error: \(error)")
            // Fallback: try regex-based extraction
            return regexFallback(rawResponse)
        }

        return actions
    }

    /// Strip markdown fences, preamble text, etc. to get clean XML.
    private func extractXML(from text: String) -> String {
        var s = text

        // Remove ```xml ... ``` or ``` ... ``` fences
        if let range = s.range(of: "```xml", options: .caseInsensitive) {
            s = String(s[range.upperBound...])
        } else if let range = s.range(of: "```") {
            s = String(s[range.upperBound...])
        }
        if let range = s.range(of: "```", options: .backwards) {
            s = String(s[..<range.lowerBound])
        }

        s = s.trimmingCharacters(in: .whitespacesAndNewlines)

        // If there's no <actions> tag, wrap it
        if !s.contains("<actions>") {
            // Try to find just <action> tags
            if s.contains("<action") {
                s = "<actions>\(s)</actions>"
            }
        }

        // Strip anything before <actions> and after </actions>
        if let startRange = s.range(of: "<actions>"),
           let endRange = s.range(of: "</actions>") {
            s = String(s[startRange.lowerBound..<endRange.upperBound])
        }

        return s
    }

    /// Regex fallback when XML parsing fails (e.g. unescaped & in descriptions).
    private func regexFallback(_ text: String) -> [PredictedAction] {
        print("[FlowTab] XMLParser: using regex fallback")
        var results: [PredictedAction] = []

        let pattern = #"<action\s+type="([^"]+)"\s+x="([^"]+)"\s+y="([^"]+)"\s+confidence="([^"]+)">(.*?)</action>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .dotMatchesLineSeparators) else {
            return []
        }

        let nsText = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))

        for match in matches {
            guard match.numberOfRanges == 6 else { continue }
            let typeStr = nsText.substring(with: match.range(at: 1))
            let xStr = nsText.substring(with: match.range(at: 2))
            let yStr = nsText.substring(with: match.range(at: 3))
            let confStr = nsText.substring(with: match.range(at: 4))
            let desc = nsText.substring(with: match.range(at: 5)).trimmingCharacters(in: .whitespacesAndNewlines)

            let type = ActionType(rawValue: typeStr) ?? .click
            let x = Double(xStr) ?? 0
            let y = Double(yStr) ?? 0
            let confidence = Double(confStr) ?? 0.5

            results.append(PredictedAction(
                type: type,
                x: CGFloat(x),
                y: CGFloat(y),
                confidence: confidence,
                description: desc
            ))
        }

        print("[FlowTab] Regex fallback found \(results.count) actions")
        return results
    }

    // MARK: - XMLParserDelegate

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        currentElement = elementName
        if elementName == "action" {
            currentAttributes = attributeDict
            currentText = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if currentElement == "action" {
            currentText += string
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "action" {
            let typeStr = currentAttributes["type"] ?? "click"
            let type = ActionType(rawValue: typeStr) ?? .click
            let x = Double(currentAttributes["x"] ?? "0") ?? 0
            let y = Double(currentAttributes["y"] ?? "0") ?? 0
            let confidence = Double(currentAttributes["confidence"] ?? "0.5") ?? 0.5
            let description = currentText.trimmingCharacters(in: .whitespacesAndNewlines)

            let action = PredictedAction(
                type: type,
                x: CGFloat(x),
                y: CGFloat(y),
                confidence: confidence,
                description: description
            )
            actions.append(action)
        }
        currentElement = ""
    }

    func parser(_ parser: XMLParser, parseErrorOccurred parseError: Error) {
        parsingError = parseError
    }
}
