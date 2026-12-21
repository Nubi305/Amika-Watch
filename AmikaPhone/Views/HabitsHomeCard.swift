// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// Round 3, habits on Home (research idea #8): each habit with one tap Done, its streak and the week as seven dots; Add
// a habit (a name and a time); a long press to change the time, undo today's Done, or remove it. A missed day is never
// named. Absent while there are none: the first is named in Chat ("new habit: drink water at 9am"). Not measured on a
// device.
import SwiftUI
import AmikaCore

struct HabitsHomeCard: View {
    @Bindable var habits = PhoneHabits.shared
    @Environment(\.amikaPalette) var palette
    @State private var adding = false
    @State private var retiming: HabitProgress?

    var body: some View {
        let colors = palette.colors
        if !habits.progress.isEmpty { card(colors) }
    }

    @ViewBuilder private func card(_ colors: AmikaColors) -> some View {
        AmikaCard {
            AmikaSectionHeader(title: "Habits", symbol: "checkmark.circle")
            ForEach(habits.progress, id: \.id) { p in
                HStack(alignment: .center, spacing: AmikaSpacing.m) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(p.name).amikaFont(AmikaType.phoneBody).foregroundStyle(colors.text)
                            .fixedSize(horizontal: false, vertical: true)
                        HabitWeekRow(week: p.week)
                        Text([p.time, p.streakText, p.weekText].filter { !$0.isEmpty }.joined(separator: " · "))
                            .amikaFont(AmikaType.phoneCaption).foregroundStyle(colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if p.doneToday {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(colors.textSecondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .accessibilityLabel("Done today")
                    } else {
                        Button("Done") { habits.done(p.id) }
                            .buttonStyle(AmikaCardButtonStyle())
                            .frame(minHeight: 44)
                            .accessibilityIdentifier("habitDone-\(p.id)")
                            .accessibilityLabel("Done: \(p.name)")
                    }
                }
                .contextMenu {
                    Button("Change time") { retiming = p }
                    if p.doneToday { Button("Not done today") { habits.undo(p.id) } }
                    Button("Remove", role: .destructive) { habits.remove(p.id) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("habitHome-\(p.id)")
            }
            Button { adding = true } label: {
                Label("Add a habit", systemImage: "plus").frame(minHeight: 44)
            }
            .buttonStyle(AmikaCardButtonStyle())
            .disabled(habits.progress.count >= Habits.maxHabits)
            .accessibilityIdentifier("habitAdd")
        }
        .sheet(isPresented: $adding) { HabitEditSheet(title: "Add a habit", name: "", hour: Habits.defaultHour, minute: 0) { name, h, m in
            habits.add(Habits.Order(name: String(name.prefix(Habits.nameLimit)), hour: h, minute: m, timed: true))
        } }
        .sheet(item: $retiming) { p in
            let (h, m) = HabitEditSheet.parts(p.time)
            HabitEditSheet(title: "Change time", name: p.name, hour: h, minute: m, nameFixed: true) { _, h, m in
                habits.retime(p.id, hour: h, minute: m)
            }
        }
    }
}

/// The week as seven dots, today last; read out as "4 of 7 this week".
struct HabitWeekRow: View {
    let week: [Bool]
    @Environment(\.amikaPalette) var palette

    var body: some View {
        let colors = palette.colors
        HStack(spacing: 4) {
            ForEach(Array(week.enumerated()), id: \.offset) { _, done in
                Circle()
                    .fill(done ? colors.text : colors.textSecondary.opacity(0.3))
                    .frame(width: 8, height: 8)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(week.filter { $0 }.count) of 7 this week")
    }
}

struct HabitEditSheet: View {
    let title: String
    @State var name: String
    @State private var time: Date
    var nameFixed = false
    let save: (String, Int, Int) -> Void
    @Environment(\.dismiss) private var dismiss

    init(title: String, name: String, hour: Int, minute: Int, nameFixed: Bool = false, save: @escaping (String, Int, Int) -> Void) {
        self.title = title
        _name = State(initialValue: name)
        _time = State(initialValue: Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date())
        self.nameFixed = nameFixed
        self.save = save
    }

    /// "9:00 AM" back to (9, 0).
    static func parts(_ time: String) -> (Int, Int) {
        let pm = time.hasSuffix("PM")
        let digits = time.split(separator: " ").first?.split(separator: ":").compactMap { Int($0) } ?? []
        guard digits.count == 2 else { return (Habits.defaultHour, 0) }
        let h = digits[0] % 12 + (pm ? 12 : 0)
        return (h, digits[1])
    }

    var body: some View {
        NavigationStack {
            Form {
                if nameFixed { Text(name) } else {
                    TextField("Drink water", text: $name).accessibilityIdentifier("habitName")
                }
                DatePicker("Every day at", selection: $time, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("habitTime")
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
                        save(name.trimmingCharacters(in: .whitespacesAndNewlines), c.hour ?? Habits.defaultHour, c.minute ?? 0)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("habitSave")
                }
            }
        }
    }
}
