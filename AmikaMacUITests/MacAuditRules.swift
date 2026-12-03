// One rule set for every Mac accessibility audit (D-048, the lead's decision after Mac app run 47039783714, in the
// notes). Every issue is printed with its element; only two kinds are skipped, each logged as AUDIT-IGNORED with its
// reason, as AuditRules does on the iPhone (D-46, D-25). Everything else fails the test.
import AppKit
import XCTest
import AmikaCore

enum MacAuditRules {
    /// The title bar's height above a window's content: the close, minimise and zoom buttons sit in it.
    static let titleBar: CGFloat = 32

    /// The handler for `performAccessibilityAudit`: true = ignored (logged), false = a failure (logged).
    @MainActor
    static func handle(_ issue: XCUIAccessibilityAuditIssue, screen: String, window: CGRect, prefix: String = "AUDIT") -> Bool {
        let element = issue.element
        let frame = element?.frame ?? .zero
        let line = "[Mac \(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' type=\(element?.elementType.rawValue ?? 0) frame=\(frame) | \(issue.detailedDescription)"

        // (a) "Parent/Child mismatch" on an element that has no place on the screen, or inside the window's title
        // bar (macOS's own window buttons): nothing of the app's to fix. Anywhere else it still fails.
        if issue.auditType == .parentChild {
            if frame.isEmpty {
                print("AUDIT-IGNORED (parent/child mismatch on an element with no frame) " + line)
                return true
            }
            if inTitleBar(frame, of: window) {
                print("AUDIT-IGNORED (parent/child mismatch in the window's title bar) " + line)
                return true
            }
        }

        // (b) "Contrast failed": measured from the element's own screenshot (ContrastMeter, WCAG). Ignored only at
        // 4.5:1 or better, with the measure in the line; under it, it fails with the measure.
        if issue.auditType == .contrast, let element {
            if let m = measure(element) {
                let measured = String(format: "%.2f:1 over %d line(s), text L=%.3f on L=%.3f", m.ratio, m.lines, m.text, m.background)
                if m.ratio >= ContrastMeter.required {
                    print("AUDIT-IGNORED (contrast measured \(measured), at least 4.5:1) " + line)
                    return true
                }
                print("\(prefix) (contrast measured \(measured), under 4.5:1) " + line)
                return false
            }
            print("\(prefix) (contrast could not be measured) " + line)
            return false
        }

        print("\(prefix) " + line)
        return false
    }

    static func inTitleBar(_ frame: CGRect, of window: CGRect) -> Bool {
        guard !window.isEmpty else { return false }
        let bar = CGRect(x: window.minX, y: window.minY, width: window.width, height: titleBar)
        return bar.contains(frame)
    }

    @MainActor
    static func measure(_ element: XCUIElement) -> ContrastMeter.Measurement? {
        guard element.exists, !element.frame.isEmpty,
              let cg = element.screenshot().image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let width = cg.width, height = cg.height
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = rgba.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        var rgb = [UInt8]()
        rgb.reserveCapacity(width * height * 3)
        for i in 0..<(width * height) {
            rgb.append(rgba[4 * i]); rgb.append(rgba[4 * i + 1]); rgb.append(rgba[4 * i + 2])
        }
        return ContrastMeter.measure(width: width, height: height, rgb: rgb)
    }
}
