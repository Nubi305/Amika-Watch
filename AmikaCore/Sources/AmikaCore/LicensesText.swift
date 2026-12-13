import Foundation

/// Settings > About > Licenses: THIRD_PARTY_NOTICES.md, bundled in the iPhone app, read as plain paragraphs. The
/// MIT and Apache-2.0 notices of what the apps ship go with the app (a licence condition, not a nicety).
public enum LicensesText {
    public struct Paragraph: Sendable, Equatable, Hashable {
        public let text: String
        public let heading: Bool
        public init(text: String, heading: Bool) {
            self.text = text
            self.heading = heading
        }
    }

    public static let title = "Licenses"
    public static let intro = "Amika is built with work by others. Their licenses ask that these notices go with the app."
    public static let missing = "The notices file is not in this build."

    /// Headings lose their marks, code fences go, wrapped lines join, and each list item starts its own line.
    public static func paragraphs(_ markdown: String?) -> [Paragraph] {
        guard let markdown else { return [Paragraph(text: missing, heading: false)] }
        var out: [Paragraph] = []
        var lines: [String] = []
        func flush() {
            defer { lines = [] }
            guard let first = lines.first else { return }
            if first.hasPrefix("#") {
                let text = first.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces)
                out.append(Paragraph(text: plain(text), heading: true))
                let rest = Array(lines.dropFirst())
                if !rest.isEmpty { out.append(Paragraph(text: plain(joined(rest)), heading: false)) }
            } else {
                out.append(Paragraph(text: plain(joined(lines)), heading: false))
            }
        }
        for raw in markdown.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") { flush(); continue }
            if line.isEmpty { flush(); continue }
            if line.hasPrefix("#") { flush() }
            lines.append(raw)
        }
        flush()
        return out.filter { !$0.text.isEmpty }
    }

    private static func joined(_ lines: [String]) -> String {
        var items: [String] = []
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("- ") {
                items.append("• " + line.dropFirst(2))
            } else if let last = items.last {
                items[items.count - 1] = last + " " + line
            } else {
                items.append(line)
            }
        }
        return items.joined(separator: "\n")
    }

    private static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
    }
}
