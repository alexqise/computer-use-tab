import Foundation
import CoreGraphics
import AppKit

struct CoordinateMapper {
    let captureSize: CGSize
    let screenBounds: CGRect

    var scaleX: CGFloat {
        screenBounds.width / captureSize.width
    }

    var scaleY: CGFloat {
        screenBounds.height / captureSize.height
    }

    /// Maps coordinates from the downscaled screenshot back to actual screen coordinates.
    func screenshotToScreen(_ point: CGPoint) -> CGPoint {
        CGPoint(
            x: screenBounds.origin.x + point.x * scaleX,
            y: screenBounds.origin.y + point.y * scaleY
        )
    }

    /// Creates a mapper for the current main screen, given the target capture resolution.
    static func forMainScreen(captureWidth: CGFloat = 1920, captureHeight: CGFloat = 1080) -> CoordinateMapper {
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let bounds = screen.frame
        let captureSize: CGSize
        let aspectRatio = bounds.width / bounds.height
        if aspectRatio > (captureWidth / captureHeight) {
            captureSize = CGSize(width: captureWidth, height: captureWidth / aspectRatio)
        } else {
            captureSize = CGSize(width: captureHeight * aspectRatio, height: captureHeight)
        }
        return CoordinateMapper(captureSize: captureSize, screenBounds: bounds)
    }
}
