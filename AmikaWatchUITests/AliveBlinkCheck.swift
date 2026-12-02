// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
// The same file is in AmikaPhoneUITests and AmikaWatchUITests (each UI test target compiles its own sources).
import XCTest
import ImageIO
import CoreGraphics

/// Screenshots of the face over time: at least two must differ (a blink was seen), and every changed pixel must lie in
/// the eye region of the drawn face (AmikaFace: eye centres at (38, 60) and (62, 60) in its 100-unit space).
enum AliveBlinkCheck {
    /// The eye region in the face's unit square, with a margin for anti-aliasing.
    static let eyes = CGRect(x: 0.24, y: 0.44, width: 0.52, height: 0.32)
    /// A channel must move by more than this (of 255) to count as changed.
    static let threshold = 40

    struct Pixels {
        let width: Int
        let height: Int
        let bytes: [UInt8]

        init?(_ png: Data) {
            guard let source = CGImageSourceCreateWithData(png as CFData, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
            width = image.width
            height = image.height
            var buffer = [UInt8](repeating: 0, count: width * height * 4)
            let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
                guard let context = CGContext(data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                              bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
                return true
            }
            guard drawn else { return nil }
            bytes = buffer
        }

        func differs(from other: Pixels, x: Int, y: Int) -> Bool {
            let i = (y * width + x) * 4
            for c in 0..<3 where abs(Int(bytes[i + c]) - Int(other.bytes[i + c])) > AliveBlinkCheck.threshold { return true }
            return false
        }
    }

    static func run(app: XCUIApplication, face: XCUIElement, name: String, test: XCTestCase, shots: Int = 10) throws {
        // Let her settle (launch transitions), then sample over several blink cycles.
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        let window = app.windows.firstMatch.frame
        var images: [Pixels] = []
        for index in 0..<shots {
            let screenshot = app.screenshot()
            let png = screenshot.pngRepresentation
            let attachment = XCTAttachment(screenshot: screenshot)
            attachment.name = "alive-blink-\(name)-\(index)"
            attachment.lifetime = .keepAlways
            test.add(attachment)
            images.append(try XCTUnwrap(Pixels(png), "screenshot \(index) did not decode"))
            RunLoop.current.run(until: Date().addingTimeInterval(0.37))
        }
        let first = images[0]
        XCTAssertTrue(images.allSatisfy { $0.width == first.width && $0.height == first.height }, "screenshot sizes differ")
        // Face frame in screenshot pixels.
        let k = CGFloat(first.width) / max(1, window.width)
        let frame = face.frame
        // The whole face (it may run past the screen's edge on a small Watch): the eye region comes from it, the
        // pixels compared are only those on screen.
        // The face is drawn square. If the reported frame is not (XCUITest clipped it at the screen's edge: CI once
        // logged 190 x 158 on the 40 mm Watch), the longer side is the real one, from the frame's top-left corner.
        let side = max(frame.width, frame.height)
        let faceBox = CGRect(x: (frame.minX - window.minX) * k, y: (frame.minY - window.minY) * k,
                             width: side * k, height: side * k)
        let box = faceBox.integral.intersection(CGRect(x: 0, y: 0, width: first.width, height: first.height))
        XCTAssertFalse(box.isEmpty, "face is off screen: \(frame)")
        let eyeBox = CGRect(x: faceBox.minX + eyes.minX * faceBox.width, y: faceBox.minY + eyes.minY * faceBox.height,
                            width: eyes.width * faceBox.width, height: eyes.height * faceBox.height)

        var changedPairs = 0
        var outside: [(Int, Int, Int)] = []
        for (a, b) in zip(images, images.dropFirst()) {
            var changed = 0
            for y in Int(box.minY)..<Int(box.maxY) {
                for x in Int(box.minX)..<Int(box.maxX) where a.differs(from: b, x: x, y: y) {
                    changed += 1
                    if !eyeBox.contains(CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)), outside.count < 20 {
                        outside.append((changedPairs, x, y))
                    }
                }
            }
            if changed > 0 { changedPairs += 1 }
        }
        print("ALIVE-BLINK [\(name)] face=\(faceBox) on screen=\(box) eyes=\(eyeBox) changed pairs=\(changedPairs)/\(images.count - 1) outside=\(outside.count)")
        XCTAssertGreaterThan(changedPairs, 0, "no blink seen in \(images.count) screenshots")
        XCTAssertTrue(outside.isEmpty, "pixels changed outside the eye region: \(outside)")
    }
}
