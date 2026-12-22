import Foundation

/// The privacy policy screen: PRIVACY.md, bundled in the iPhone app and opened from the first-run disclaimer (App
/// Review 5.1.1: the policy is easy to reach in the app). Read as LicensesText reads the notices, with two more rules:
/// the comments that name each row's source files go, and each table row reads as labelled lines under its header.
public enum PrivacyText {
    public static let title = "Privacy Policy"
    public static let intro = "What Amika keeps, where, for how long, and how to delete it."
    public static let missing = "The privacy policy is not in this build."

    public static func paragraphs(_ markdown: String?) -> [LicensesText.Paragraph] {
        guard let markdown else { return [LicensesText.Paragraph(text: missing, heading: false)] }
        var header: [String]?
        var lines: [String] = []
        for raw in markdown.components(separatedBy: "\n") {
            let line = withoutComments(raw).trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("|") else {
                header = nil
                lines.append(line.isEmpty ? "" : withoutComments(raw).replacingOccurrences(of: "\\s+$", with: "",
                                                                                         options: .regularExpression))
                continue
            }
            let cells = line.trimmingCharacters(in: CharacterSet(charactersIn: "|"))
                .components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            if cells.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0 == "-" || $0 == ":" } }) { continue }  // |---|
            guard let names = header else { header = cells; continue }
            // A row is its own paragraph: the first cell, then "Name: value" for each other cell.
            var row = [cells.first ?? ""]
            for (index, cell) in cells.enumerated().dropFirst() where !cell.isEmpty {
                row.append(index < names.count ? "\(names[index]): \(cell)" : cell)
            }
            lines.append("")
            lines.append(row.joined(separator: "\u{2028}"))
            lines.append("")
        }
        return LicensesText.paragraphs(lines.joined(separator: "\n")).map {
            LicensesText.Paragraph(text: $0.text.replacingOccurrences(of: "\u{2028}", with: "\n"), heading: $0.heading)
        }
    }

    private static func withoutComments(_ line: String) -> String {
        line.replacingOccurrences(of: "<!--.*?-->", with: "", options: .regularExpression)
    }
}
