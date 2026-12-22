// Round 3, birthdays and our dates: the dates she keeps, on the memory screen. Each shows whose it is, the day, and
// where it came from (their words, their contacts, our first day); swipe to Forget. Delete All takes them with the
// rest. Not measured: on a real iPhone.
import SwiftUI
import AmikaCore

struct MemoryDatesSection: View {
    /// Loaded by the memory screen when it appears (MemoryView's task).
    @Binding var dates: [DateToRemember]
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        if !dates.isEmpty {
            Section {
                ForEach(dates) { date in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Self.title(date))
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                        Text(Self.from(date))
                            .amikaFont(AmikaType.phoneCaption)
                            .foregroundStyle(colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(minHeight: 44, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .listRowBackground(Color(palette.surface))
                    .swipeActions {
                        Button("Forget", role: .destructive) {
                            PhoneBirthdays.forget(date.key)
                            load()
                        }
                    }
                    .accessibilityAction(named: "Forget") {
                        PhoneBirthdays.forget(date.key)
                        load()
                    }
                }
            } header: {
                Text("Dates she remembers").foregroundStyle(colors.text)
            }
            .accessibilityIdentifier("memoryDates")
        }
    }

    private func load() { Task { dates = await PhoneBirthdays.shown() } }

    static func day(_ date: DateToRemember) -> String {
        var c = DateComponents()
        c.month = date.month
        c.day = date.day
        c.year = 2000  // a leap year, so Feb 29 shows
        guard let d = Calendar(identifier: .gregorian).date(from: c) else { return "" }
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMMd")
        f.timeZone = Calendar(identifier: .gregorian).timeZone
        return f.string(from: d)
    }

    static func title(_ date: DateToRemember) -> String {
        let who = date.who.isEmpty ? "Your" : date.who.prefix(1).uppercased() + date.who.dropFirst() + "'s"
        switch date.kind {
        case .birthday: return "\(who) birthday, \(day(date))"
        case .anniversary: return "\(who) anniversary, \(day(date))"
        case .firstTalk: return "The day we first talked, \(day(date))" + (date.year.map { ", \($0)" } ?? "")
        }
    }

    static func from(_ date: DateToRemember) -> String {
        switch date.source {
        case .contacts: return "From your contacts"
        case .ours: return "Our first day"
        case .told:
            let when = date.toldAt.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? ""
            let words = date.words.map { "“\($0)”" } ?? ""
            return ["You told me", when.isEmpty ? nil : "on \(when)", words.isEmpty ? nil : words]
                .compactMap { $0 }.joined(separator: " ")
        }
    }
}
