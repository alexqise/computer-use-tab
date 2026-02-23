import Foundation
import CoreGraphics

enum ActionType: String {
    case click
    case doubleClick = "double_click"
    case rightClick = "right_click"
}

struct PredictedAction {
    let type: ActionType
    let x: CGFloat
    let y: CGFloat
    let confidence: Double
    let description: String

    var screenPoint: CGPoint {
        CGPoint(x: x, y: y)
    }

    var displayLabel: String {
        let prefix: String
        switch type {
        case .click: prefix = "Click"
        case .doubleClick: prefix = "Double-click"
        case .rightClick: prefix = "Right-click"
        }
        return "\(prefix): \(description)"
    }
}
