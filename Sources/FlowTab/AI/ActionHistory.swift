import Foundation
import CoreGraphics

final class ActionHistory {
    private var entries: [ActionHistoryEntry] = []
    private let maxSize = 20

    func record(action: PredictedAction, appName: String) {
        let entry = ActionHistoryEntry(
            timestamp: Date(),
            actionType: action.type,
            targetDescription: action.description,
            appName: appName,
            coordinates: action.screenPoint
        )
        entries.append(entry)
        if entries.count > maxSize {
            entries.removeFirst(entries.count - maxSize)
        }
    }

    /// Returns a weighted recency summary for the predictor model.
    /// Last 5: full detail. 6-15: medium. 16-20: brief.
    func weightedSummary() -> String {
        guard !entries.isEmpty else { return "No previous actions recorded." }

        var lines: [String] = []
        let count = entries.count

        for (i, entry) in entries.reversed().enumerated() {
            let position = i + 1
            if position <= 5 {
                lines.append("\(position). \(entry.fullDetail())")
            } else if position <= 15 {
                lines.append("\(position). \(entry.mediumDetail())")
            } else {
                lines.append("\(position). \(entry.briefDetail())")
            }
        }

        return "Recent actions (most recent first, \(count) total):\n" + lines.joined(separator: "\n")
    }

    var isEmpty: Bool { entries.isEmpty }
    var count: Int { entries.count }
}
