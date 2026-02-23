import Foundation
import CoreGraphics

struct ActionHistoryEntry {
    let timestamp: Date
    let actionType: ActionType
    let targetDescription: String
    let appName: String
    let coordinates: CGPoint

    func fullDetail() -> String {
        let time = Self.formatter.string(from: timestamp)
        return "[\(time)] \(actionType.rawValue) at (\(Int(coordinates.x)),\(Int(coordinates.y))) on \"\(targetDescription)\" in \(appName)"
    }

    func mediumDetail() -> String {
        return "\(actionType.rawValue): \"\(targetDescription)\" in \(appName)"
    }

    func briefDetail() -> String {
        return "\(actionType.rawValue) in \(appName)"
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()
}
