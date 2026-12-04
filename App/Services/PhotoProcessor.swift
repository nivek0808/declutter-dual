import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

struct PhotoProcessor: Sendable {
    /// Resizes image to max 720px on the longest edge and re-encodes without EXIF/GPS metadata.
    static func processForLocalArchive(_ image: UIImage, maxDimension: CGFloat = 720) -> Data? {
        let normalized = normalizeOrientation(image)
        let originalSize = normalized.size
        guard originalSize.width > 0, originalSize.height > 0 else { return nil }

        let scale = min(1.0, maxDimension / max(originalSize.width, originalSize.height))
        let targetSize = CGSize(
            width: floor(originalSize.width * scale),
            height: floor(originalSize.height * scale)
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let resized = renderer.image { _ in
            normalized.draw(in: CGRect(origin: .zero, size: targetSize))
        }

        guard let cgImage = resized.cgImage else {
            return resized.jpegData(compressionQuality: 0.78)
        }

        // Write via CGImageDestination with empty properties dictionary so EXIF/GPS is stripped cleanly.
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            return resized.jpegData(compressionQuality: 0.78)
        }

        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.78
        ]
        CGImageDestinationAddImage(destination, cgImage, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            return resized.jpegData(compressionQuality: 0.78)
        }
        return output as Data
    }

    private static func normalizeOrientation(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }
}
