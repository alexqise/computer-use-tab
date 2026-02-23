import Foundation
import CoreGraphics
import AppKit

struct CaptureResult {
    let base64JPEG: String
    let captureSize: CGSize
    let screenBounds: CGRect
}

final class ScreenCapture {
    private let targetWidth: CGFloat = 1920
    private let targetHeight: CGFloat = 1080
    private let jpegQuality: CGFloat = 0.8

    func capture() -> CaptureResult? {
        guard let screen = NSScreen.main else { return nil }
        let screenBounds = screen.frame

        // Capture the main display
        let displayID = CGMainDisplayID()
        guard let cgImage = CGDisplayCreateImage(displayID) else { return nil }

        // Downscale to target resolution
        let aspectRatio = CGFloat(cgImage.width) / CGFloat(cgImage.height)
        let targetSize: CGSize
        if aspectRatio > (targetWidth / targetHeight) {
            targetSize = CGSize(width: targetWidth, height: targetWidth / aspectRatio)
        } else {
            targetSize = CGSize(width: targetHeight * aspectRatio, height: targetHeight)
        }

        guard let resized = resize(cgImage: cgImage, to: targetSize) else { return nil }
        guard let jpegData = jpegData(from: resized, quality: jpegQuality) else { return nil }

        let base64 = jpegData.base64EncodedString()

        return CaptureResult(
            base64JPEG: base64,
            captureSize: targetSize,
            screenBounds: screenBounds
        )
    }

    func frontmostAppName() -> String {
        NSWorkspace.shared.frontmostApplication?.localizedName ?? "Unknown"
    }

    private func resize(cgImage: CGImage, to size: CGSize) -> CGImage? {
        let width = Int(size.width)
        let height = Int(size.height)
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        context.interpolationQuality = .high
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    private func jpegData(from cgImage: CGImage, quality: CGFloat) -> Data? {
        let bitmapRep = NSBitmapImageRep(cgImage: cgImage)
        return bitmapRep.representation(using: .jpeg, properties: [.compressionFactor: quality])
    }
}
