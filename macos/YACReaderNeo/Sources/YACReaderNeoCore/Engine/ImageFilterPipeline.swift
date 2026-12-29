import AppKit
import CoreImage
import Foundation

public struct ImageAdjustment: Equatable, Sendable {
    /// 0 to 100 (0 = neutral)
    public var brightness: Double
    /// 0 to 250 (100 = neutral)
    public var contrast: Double
    /// 0 to 250 (100 = neutral)
    public var gamma: Double
    /// 0, 90, 180, 270
    public var rotationDegrees: Int

    public init(brightness: Double = 0, contrast: Double = 100, gamma: Double = 100, rotationDegrees: Int = 0) {
        self.brightness = brightness
        self.contrast = contrast
        self.gamma = gamma
        self.rotationDegrees = rotationDegrees
    }

    public var isIdentity: Bool {
        abs(brightness) < 0.01 && abs(contrast - 100) < 0.01 && abs(gamma - 100) < 0.01 && (rotationDegrees % 360 == 0)
    }
}

public enum ImageFilterPipeline {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    public static func apply(_ adjustment: ImageAdjustment, to image: NSImage) -> NSImage {
        if adjustment.isIdentity { return image }
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return image
        }

        var ciImage = CIImage(cgImage: cgImage)

        if abs(adjustment.brightness) >= 0.01 || abs(adjustment.contrast - 100) >= 0.01 {
            if let filter = CIFilter(name: "CIColorControls") {
                filter.setValue(ciImage, forKey: kCIInputImageKey)
                filter.setValue(adjustment.brightness / 200.0, forKey: kCIInputBrightnessKey)
                filter.setValue(adjustment.contrast / 100.0, forKey: kCIInputContrastKey)
                if let out = filter.outputImage { ciImage = out }
            }
        }

        if abs(adjustment.gamma - 100) >= 0.01 {
            if let filter = CIFilter(name: "CIGammaAdjust") {
                filter.setValue(ciImage, forKey: kCIInputImageKey)
                let power = max(0.2, adjustment.gamma / 100.0)
                filter.setValue(power, forKey: "inputPower")
                if let out = filter.outputImage { ciImage = out }
            }
        }

        let normalizedRot = ((adjustment.rotationDegrees % 360) + 360) % 360
        if normalizedRot != 0 {
            let radians = -CGFloat(normalizedRot) * .pi / 180.0
            ciImage = ciImage.transformed(by: CGAffineTransform(rotationAngle: radians))
        }

        let extent = ciImage.extent
        guard !extent.isEmpty, let outCG = ciContext.createCGImage(ciImage, from: extent) else {
            return image
        }
        return NSImage(cgImage: outCG, size: NSSize(width: extent.width, height: extent.height))
    }
}
