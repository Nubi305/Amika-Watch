// Her eyes on this iPhone (docs/briefs/phone-look.md). Written on Linux; compiled and judged by the macOS CI.
// - LookPicture: a picture's bytes (Photos, the camera, the share sheet) to LookPixels, off the main thread. Only
//   pixels come out: ImageIO's thumbnail, turned upright and shrunk to the model's side, drawn into a plain RGB
//   buffer. Location and every other metadata stay behind in the bytes, which the caller drops after this call.
// - PhoneLookEyes: who looks now (AmikaCore LookEyes.decide) from what this iPhone knows.
// - LookCameraSheet: the camera, for Chat's camera button.
// Never a trap on a picture's path: a picture that will not decode is nil (LookTrouble.unreadable), never a `!`.
import AmikaCore
import Foundation
import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers

enum LookPicture {
    /// The largest side ImageIO is asked to decode to: the model's own (LookPixels.modelSide).
    static let maxSide = LookPixels.modelSide

    /// Pixels only, upright, at most `maxSide` on a side. Nil for bytes ImageIO cannot read. Runs where it is
    /// called: callers use `decode` (off the main thread).
    nonisolated static func pixels(_ data: Data) -> LookPixels? {
        guard !data.isEmpty,
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) > 0 else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,  // EXIF orientation applied: upright, then dropped
            kCGImageSourceThumbnailMaxPixelSize: maxSide,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return pixels(image)
    }

    /// A CGImage drawn into RGBA and kept as RGB.
    nonisolated static func pixels(_ image: CGImage) -> LookPixels? {
        let width = image.width, height = image.height
        guard width > 0, height > 0, width <= 8192, height <= 8192 else { return nil }
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = rgba.withUnsafeMutableBytes { buffer -> Bool in
            guard let base = buffer.baseAddress,
                  let context = CGContext(data: base, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        return LookPixels(width: width, height: height, rgba: rgba)?.downscaled(maxSide: maxSide)
    }

    /// `pixels`, off the main thread.
    static func decode(_ data: Data) async -> LookPixels? {
        await Task.detached(priority: .userInitiated) { pixels(data) }.value
    }

    /// A camera photo: its JPEG made and read off the main thread (UIImage is safe to read from any thread).
    static func decode(_ image: UIImage) async -> LookPixels? {
        nonisolated(unsafe) let photo = image
        return await Task.detached(priority: .userInitiated) { () -> LookPixels? in
            guard let data = photo.jpegData(compressionQuality: 0.92) else { return nil }
            return pixels(data)
        }.value
    }

    /// For the Mac's Look route: the pixels as a new JPEG, so nothing but pixels leaves this iPhone (no location, no
    /// camera, no time). Off the main thread.
    nonisolated static func jpeg(_ pixels: LookPixels) -> Data? {
        let width = pixels.width, height = pixels.height
        guard width > 0, height > 0, pixels.rgb.count == width * height * 3 else { return nil }
        var rgba = [UInt8](repeating: 255, count: width * height * 4)
        for i in 0..<(width * height) {
            rgba[i * 4] = pixels.rgb[i * 3]
            rgba[i * 4 + 1] = pixels.rgb[i * 3 + 1]
            rgba[i * 4 + 2] = pixels.rgb[i * 3 + 2]
        }
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let image: CGImage? = rgba.withUnsafeMutableBytes { buffer in
            guard let base = buffer.baseAddress,
                  let context = CGContext(data: base, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
            return context.makeImage()
        }
        guard let image else { return nil }
        let out = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(out as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return out as Data
    }
}

/// A picture the person chose in Chat, waiting for Send: its pixels only (never the file it came from).
struct LookAttachment: Equatable {
    let pixels: LookPixels
    let from: Source
    enum Source: String { case camera, photos }
}

/// Who looks now, from what this iPhone knows (AmikaCore LookEyes.decide, tested on Linux).
@MainActor
enum PhoneLookEyes {
    static func now(lookOn: Bool, macPaired: Bool) -> LookEyes {
        #if DEBUG
        if let seeded = seeded { return seeded }
        #endif
        let download = MindDownload.shared
        let memory = download.eyesReady ? LookMemory.trouble(availableBytes: PhonePocket.availableMemory(),
                                                               residentBytes: PhoneHerMind.shared.residentBytes) : nil
        return LookEyes.decide(lookOn: lookOn, mindReady: download.ready, eyesReady: download.eyesReady,
                               eyesDone: download.eyesDone, eyesBytes: download.eyes?.bytes, memory: memory, macPaired: macPaired,
                               eyesFit: download.eyesFit, eyesPaused: download.eyesPaused)
    }

    #if DEBUG
    /// -AmikaUITest -AmikaSeedLookEyes phone|noMind|noEyes|downloading|lowMemory|mac|off|paused|otherMind: a fixed answer, so
    /// LookUITests can check what the camera button says in each state (debug builds only).
    static let seeded: LookEyes? = {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-AmikaUITest"), let i = args.firstIndex(of: "-AmikaSeedLookEyes"), i + 1 < args.count else { return nil }
        let eyes = 851_251_104
        switch args[i + 1] {
        case "phone": return .phone
        case "noMind": return .cannot(.noMind)
        case "noEyes": return .cannot(.noEyes(bytes: eyes))
        case "downloading": return .cannot(.eyesDownloading(done: eyes / 4, total: eyes))
        case "lowMemory": return .cannot(.tooLittleMemory(available: 2_100_000_000, needed: LookMemory.needed))
        case "mac": return .mac(because: .noEyes(bytes: eyes))
        case "off": return .cannot(.lookOff)
        case "paused": return .cannot(.eyesPaused(done: eyes / 3, total: eyes))
        case "otherMind": return .cannot(.otherMind)
        default: return nil
        }
    }()
    #endif
}

/// The camera for Chat's camera button. The photo comes back as a UIImage and is read into pixels off the main thread.
struct LookCameraSheet: UIViewControllerRepresentable {
    let onPicked: @MainActor (UIImage?) -> Void

    static var available: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    func makeCoordinator() -> Coordinator { Coordinator(onPicked: onPicked) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onPicked: @MainActor (UIImage?) -> Void
        init(onPicked: @escaping @MainActor (UIImage?) -> Void) { self.onPicked = onPicked }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onPicked(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onPicked(nil) }
    }
}
