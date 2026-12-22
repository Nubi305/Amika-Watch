// Runs on the macOS runner (.github/workflows/art-proof.yml); not compiled in the Linux container.
// The same file is in AmikaPhoneUITests, AmikaWatchUITests and AmikaMacUITests (each UI test target compiles its own
// sources; art/test_proofpack.py checks the copies match each other and the colours match art/proofpack.py).
import XCTest
import ImageIO
import CoreGraphics

/// The art-pack proof (docs/ALIVE.md "Proof on a simulator"): which art is on screen, read from a screenshot.
/// The made-up pack (art/proofpack.py) is a green block head whose eye and mouth states each have one flat colour;
/// the placeholder's glow has none of those colours. So the share of the face's pixels in each colour says whether
/// the pack is drawn, and which eye and mouth state.
enum ArtProofCheck {
    // art/proofpack.py HEAD, EYES, MOUTHS (mouth "closed" is a dark bar and is not looked for).
    static let head = (0, 200, 0)
    static let eyeColours = [
        "open": (0, 0, 255),
        "half": (0, 255, 255),
        "closed": (255, 255, 0),
        "happy_closed": (255, 128, 0),
    ]
    static let mouthColours = [
        "a": (255, 0, 255),
        "i": (255, 0, 0),
        "u": (128, 0, 255),
        "e": (160, 80, 0),
        "o": (255, 0, 128),
        "smile": (0, 128, 128),
    ]
    /// A pixel counts as a colour when every channel is within this (of 255).
    static let tolerance = 36
    /// The head fills 65% of the pack's canvas; a Watch may cut part of it off at the screen's edge.
    static let headShare = 0.25
    /// The smallest shape (the mouth "u") is 0.9% of the canvas; an eye state is 1.4% or more.
    static let stateShare = 0.004
    /// At most about this many pixels of the face are read per look, on a regular grid (every k-th pixel of every
    /// k-th row): the iPhone's face box is about 1.4 million pixels, and reading each one in the Debug test runner
    /// made its looks 3 to 16 s apart (art-proof run 47317195892). The smallest state, 0.4% of the box, still covers
    /// hundreds of grid points; a Watch's face is under this, so it is read whole as before.
    static let maxSamples = 250_000
    /// The same colours as arrays (a dictionary's `first(where:)` per pixel was part of the cost).
    static let eyeList = eyeColours.sorted { $0.key < $1.key }
    static let mouthList = mouthColours.sorted { $0.key < $1.key }
    /// Where the workflow says the proof is on, when the test runner's environment does not carry it.
    static let modeFile = "/tmp/amika-art-proof/mode"

    /// "pack" (the Bridge serves the made-up pack), "nopack" (it serves none), or nil: not the proof's run, skip.
    static var mode: String? {
        if let mode = ProcessInfo.processInfo.environment["AMIKA_ART_PROOF"], !mode.isEmpty { return mode }
        guard let text = try? String(contentsOfFile: modeFile, encoding: .utf8) else { return nil }
        let mode = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return mode.isEmpty ? nil : mode
    }

    static func skipUnlessProof(_ wanted: String? = nil) throws -> String {
        guard let mode else { throw XCTSkip("the art-pack proof runs in .github/workflows/art-proof.yml only") }
        if let wanted, mode != wanted { throw XCTSkip("this test is for the proof's '\(wanted)' phase, this is '\(mode)'") }
        return mode
    }

    /// What one screenshot shows inside the face.
    struct Seen: CustomStringConvertible {
        var pixels = 0
        var head = 0.0
        var eyes: [String: Double] = [:]
        var mouths: [String: Double] = [:]

        var showsPack: Bool { head >= ArtProofCheck.headShare }
        /// The eye state drawn (the largest share over the threshold), nil when none of the pack's.
        var eyeState: String? { Self.top(eyes) }
        /// The mouth state drawn; nil for the closed mouth (or the placeholder).
        var mouthState: String? { Self.top(mouths) }

        static func top(_ shares: [String: Double]) -> String? {
            shares.filter { $0.value >= ArtProofCheck.stateShare }.max { $0.value < $1.value }?.key
        }

        var description: String {
            func list(_ shares: [String: Double]) -> String {
                shares.filter { $0.value > 0 }.sorted { $0.key < $1.key }
                    .map { "\($0.key)=\(String(format: "%.4f", $0.value))" }.joined(separator: ",")
            }
            return "pixels=\(pixels) head=\(String(format: "%.3f", head)) eyes[\(list(eyes))] mouths[\(list(mouths))]"
        }
    }

    /// Decoded screenshot pixels in sRGB (a simulator screenshot may be tagged Display P3; the colours compared are sRGB).
    struct Pixels {
        let width: Int
        let height: Int
        let bytes: [UInt8]

        init?(_ png: Data) {
            guard let source = CGImageSourceCreateWithData(png as CFData, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
                  let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
            width = image.width
            height = image.height
            var buffer = [UInt8](repeating: 0, count: width * height * 4)
            let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
                guard let context = CGContext(data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                              bytesPerRow: image.width * 4, space: space,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
                return true
            }
            guard drawn else { return nil }
            bytes = buffer
        }

        /// The pixel at (x, y), kept inside the picture: red, green, blue.
        func colour(x: Int, y: Int) -> [Int] {
            let i = (min(max(0, y), height - 1) * width + min(max(0, x), width - 1)) * 4
            return bytes[i..<(i + 3)].map(Int.init)
        }

        func isColour(_ colour: (Int, Int, Int), x: Int, y: Int) -> Bool {
            let i = (y * width + x) * 4
            return abs(Int(bytes[i]) - colour.0) <= ArtProofCheck.tolerance && abs(Int(bytes[i + 1]) - colour.1) <= ArtProofCheck.tolerance
                && abs(Int(bytes[i + 2]) - colour.2) <= ArtProofCheck.tolerance
        }
    }

    /// The face's square in screenshot pixels, from one screenshot now (for `look(box:)`).
    static func faceBox(app: XCUIApplication, face: XCUIElement) throws -> CGRect {
        let pixels = try XCTUnwrap(Pixels(app.screenshot().pngRepresentation), "screenshot did not decode")
        return faceBox(app: app, face: face, pixels: pixels)
    }

    /// The face's square in screenshot pixels, the part of it on screen (as AliveBlinkCheck works it out).
    static func faceBox(app: XCUIApplication, face: XCUIElement, pixels: Pixels) -> CGRect {
        let window = app.windows.firstMatch.frame
        let k = CGFloat(pixels.width) / max(1, window.width)
        let frame = face.frame
        let side = max(frame.width, frame.height)
        // Home may show her wider than the screen, cut at both sides (phone-amika; as AliveBlinkCheck).
        let cutBothSides = frame.width < frame.height - 1 && frame.minX <= window.minX + 1 && frame.maxX >= window.maxX - 1
        let x = cutBothSides ? frame.midX - side / 2 : frame.minX
        let box = CGRect(x: (x - window.minX) * k, y: (frame.minY - window.minY) * k, width: side * k, height: side * k)
        return box.integral.intersection(CGRect(x: 0, y: 0, width: pixels.width, height: pixels.height))
    }

    static func read(_ pixels: Pixels, box: CGRect) -> Seen {
        var seen = Seen()
        guard !box.isEmpty else { return seen }
        var headCount = 0
        var eyeCounts: [String: Int] = [:]
        var mouthCounts: [String: Int] = [:]
        let area = Double(Int(box.width) * Int(box.height))
        let step = max(1, Int((area / Double(maxSamples)).squareRoot().rounded(.up)))
        var sampled = 0
        for y in stride(from: Int(box.minY), to: Int(box.maxY), by: step) {
            for x in stride(from: Int(box.minX), to: Int(box.maxX), by: step) {
                sampled += 1
                if pixels.isColour(head, x: x, y: y) {
                    headCount += 1
                    continue
                }
                if let eye = eyeList.first(where: { pixels.isColour($0.value, x: x, y: y) }) {
                    eyeCounts[eye.key, default: 0] += 1
                } else if let mouth = mouthList.first(where: { pixels.isColour($0.value, x: x, y: y) }) {
                    mouthCounts[mouth.key, default: 0] += 1
                }
            }
        }
        // Shares of the pixels read (all of them, or the grid's).
        let total = Double(sampled)
        seen.pixels = Int(total)
        seen.head = Double(headCount) / max(1, total)
        seen.eyes = eyeCounts.mapValues { Double($0) / max(1, total) }
        seen.mouths = mouthCounts.mapValues { Double($0) / max(1, total) }
        return seen
    }

    /// One look at the face now. `keep`: attach the screenshot under `name` (it ends up in the job log).
    @discardableResult
    /// `box`: the face's square from `faceBox(app:face:)`, worked out once by a test that looks many times (the
    /// face's frame is an accessibility query, which waits while the app is busy); nil: worked out for this look.
    static func look(app: XCUIApplication, face: XCUIElement, name: String, test: XCTestCase, keep: Bool = true,
                     box: CGRect? = nil) throws -> Seen {
        let screenshot = app.screenshot()
        if keep {
            let attachment = XCTAttachment(screenshot: screenshot)
            attachment.name = name
            attachment.lifetime = .keepAlways
            test.add(attachment)
        }
        let pixels = try XCTUnwrap(Pixels(screenshot.pngRepresentation), "screenshot did not decode")
        let seen = read(pixels, box: box ?? faceBox(app: app, face: face, pixels: pixels))
        print("ART-PROOF [\(name)] \(seen)")
        return seen
    }

    /// Looks until `done` says so or `timeout` passes; returns the last look. Only the last screenshot is kept.
    static func wait(app: XCUIApplication, face: XCUIElement, name: String, test: XCTestCase, timeout: TimeInterval,
                     until done: (Seen) -> Bool) throws -> Seen {
        let deadline = Date().addingTimeInterval(timeout)
        while true {
            let seen = try look(app: app, face: face, name: name, test: test, keep: false)
            if done(seen) || Date() >= deadline { return try look(app: app, face: face, name: name, test: test) }
            RunLoop.current.run(until: Date().addingTimeInterval(1))
        }
    }

    /// Several looks over time: the eye and mouth states seen, in order. `gap` between looks.
    static func watch(app: XCUIApplication, face: XCUIElement, name: String, test: XCTestCase, looks: Int, gap: TimeInterval,
                      box: CGRect? = nil) throws -> [Seen] {
        var all: [Seen] = []
        for index in 0..<looks {
            all.append(try look(app: app, face: face, name: "\(name)-\(index)", test: test, keep: index < 6, box: box))
            RunLoop.current.run(until: Date().addingTimeInterval(gap))
        }
        return all
    }
}
