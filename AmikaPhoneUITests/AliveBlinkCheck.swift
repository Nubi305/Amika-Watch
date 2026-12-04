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

    /// Screenshots over time, the whole face's box in screenshot pixels, and the part of it on screen.
    static func capture(app: XCUIApplication, face: XCUIElement, name: String, test: XCTestCase,
                        shots: Int) throws -> (images: [Pixels], faceBox: CGRect, box: CGRect) {
        // Let her settle (launch transitions), then sample over several cycles.
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        let window = app.windows.firstMatch.frame
        var images: [Pixels] = []
        for index in 0..<shots {
            let screenshot = app.screenshot()
            let png = screenshot.pngRepresentation
            let attachment = XCTAttachment(screenshot: screenshot)
            attachment.name = "alive-\(name)-\(index)"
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
        // The whole face (it may run past the screen's edge on a small Watch): the regions come from it, the
        // pixels compared are only those on screen.
        // The face is drawn square. If the reported frame is not (XCUITest clipped it at the screen's edge: CI once
        // logged 190 x 158 on the 40 mm Watch), the longer side is the real one, from the frame's top-left corner.
        // iPhone Home (phone-amika): she may be wider than the screen, centred and cut at both sides. A frame
        // clipped there spans the whole window's width and is taller than wide: the real square shares its centre.
        let side = max(frame.width, frame.height)
        let cutBothSides = frame.width < frame.height - 1 && frame.minX <= window.minX + 1 && frame.maxX >= window.maxX - 1
        let x = cutBothSides ? frame.midX - side / 2 : frame.minX
        let faceBox = CGRect(x: (x - window.minX) * k, y: (frame.minY - window.minY) * k,
                             width: side * k, height: side * k)
        print("ALIVE-FACE-FRAME [\(name)] frame=\(frame) window=\(window) cutBothSides=\(cutBothSides)")
        let box = faceBox.integral.intersection(CGRect(x: 0, y: 0, width: first.width, height: first.height))
        XCTAssertFalse(box.isEmpty, "face is off screen: \(frame)")
        return (images, faceBox, box)
    }

    static func region(_ unit: CGRect, in faceBox: CGRect) -> CGRect {
        CGRect(x: faceBox.minX + unit.minX * faceBox.width, y: faceBox.minY + unit.minY * faceBox.height,
               width: unit.width * faceBox.width, height: unit.height * faceBox.height)
    }

    static func run(app: XCUIApplication, face: XCUIElement, name: String, test: XCTestCase, shots: Int = 10) throws {
        let (images, faceBox, box) = try capture(app: app, face: face, name: "blink-\(name)", test: test, shots: shots)
        let eyeBox = region(eyes, in: faceBox)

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

/// docs/briefs/motion.md: her head moves on her shoulders. `-AmikaAliveHeadTest` keeps everything still except the
/// head, which turns 6 degrees about the neck and back every 1.2 s. Screenshots over time must change in the head, and
/// never in the collar below the chin (AmikaFace: the collar is the body and stays).
enum AliveHeadCheck {
    /// The collar's middle, below the chin and clear of the hair at any turn, in the face's unit square.
    static let shoulders = CGRect(x: 0.30, y: 0.93, width: 0.40, height: 0.07)
    /// The head: hair and face above the chin.
    static let head = CGRect(x: 0.05, y: 0.05, width: 0.90, height: 0.75)

    static func run(app: XCUIApplication, face: XCUIElement, name: String, test: XCTestCase, shots: Int = 8) throws {
        let (images, faceBox, box) = try AliveBlinkCheck.capture(app: app, face: face, name: "head-\(name)", test: test, shots: shots)
        let headBox = AliveBlinkCheck.region(head, in: faceBox).intersection(box)
        let shoulderBox = AliveBlinkCheck.region(shoulders, in: faceBox).intersection(box)
        var headPairs = 0
        var shoulderChanges: [(Int, Int, Int)] = []
        for (n, (a, b)) in zip(images, images.dropFirst()).enumerated() {
            var inHead = 0
            for y in Int(headBox.minY)..<Int(headBox.maxY) {
                for x in Int(headBox.minX)..<Int(headBox.maxX) where a.differs(from: b, x: x, y: y) { inHead += 1 }
            }
            if inHead > 50 { headPairs += 1 }
            for y in Int(shoulderBox.minY)..<Int(shoulderBox.maxY) {
                for x in Int(shoulderBox.minX)..<Int(shoulderBox.maxX) where a.differs(from: b, x: x, y: y) {
                    if shoulderChanges.count < 20 { shoulderChanges.append((n, x, y)) }
                }
            }
        }
        print("ALIVE-HEAD [\(name)] face=\(faceBox) head=\(headBox) shoulders=\(shoulderBox) head pairs=\(headPairs)/\(images.count - 1) shoulder changes=\(shoulderChanges.count)")
        XCTAssertGreaterThan(headPairs, 0, "her head did not move in \(images.count) screenshots")
        if shoulderBox.isEmpty {
            print("ALIVE-HEAD [\(name)] the shoulders are off screen: shoulders staying not measured")
        } else {
            XCTAssertTrue(shoulderChanges.isEmpty, "her shoulders moved: \(shoulderChanges)")
        }
    }
}
