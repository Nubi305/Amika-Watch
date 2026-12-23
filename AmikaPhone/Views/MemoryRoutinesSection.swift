// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// routines step 7 (docs/briefs/routines.md): "Your routines" on the memory screen. Each routine with its days, steps
// and alarm (and when the alarm is a notification or was not set, it says so; so does a routine that gets no nudge, and an alarm iOS would not cancel); Edit (name, days, each step's words and
// time, a step taken out, and the alarm on or off at a time: review-66 SHOULD 5, so an offer left unanswered can still
// be taken up), Pause or Resume, and Forget. Delete All takes them with the rest of her private files. Not measured: on
// a real iPhone.
import SwiftUI
import AmikaCore

struct MemoryRoutinesSection: View {
    @Environment(\.amikaPalette) var palette
    @State private var editing: Routine?

    var body: some View {
        let colors = palette.colors
        let routines = PhoneRoutines.shared.routines
        let stillSet = PhoneRoutines.shared.stillSet  // shown with no routines too: after a Forget or Delete All
        if !routines.isEmpty || stillSet != nil {
            Section {
                if let stillSet {
                    Text(stillSet)
                        .amikaFont(AmikaType.phoneCaption)
                        .foregroundStyle(colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .listRowBackground(Color(palette.surface))
                        .accessibilityIdentifier("memoryRoutineStillSet")
                }
                ForEach(routines) { r in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.name + (r.paused ? " · paused" : ""))
                            .amikaFont(AmikaType.phoneBody)
                            .foregroundStyle(colors.text)
                        Text(Routines.daysText(r.days).capitalizedFirst + ": " + RoutineTold.stepsText(r.steps))
                            .amikaFont(AmikaType.phoneCaption)
                            .foregroundStyle(colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let a = r.alarm {
                            Text("Alarm at \(RoutineTold.clock(a.hour, a.minute))")
                                .amikaFont(AmikaType.phoneCaption)
                                .foregroundStyle(colors.textSecondary)
                            if let note = PhoneRoutines.shared.alarmNote(r.id) {
                                Text(note)
                                    .amikaFont(AmikaType.phoneCaption)
                                    .foregroundStyle(colors.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if let none = PhoneRoutines.shared.noNudgeNote(r) {
                            Text(none)
                                .amikaFont(AmikaType.phoneCaption)
                                .foregroundStyle(colors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(minHeight: 44, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .listRowBackground(Color(palette.surface))
                    .swipeActions {
                        Button("Forget", role: .destructive) { PhoneRoutines.shared.forget(r.id) }
                        Button(r.paused ? "Resume" : "Pause") { PhoneRoutines.shared.pause(r.id, !r.paused) }
                        Button("Edit") { editing = r }
                    }
                    .accessibilityAction(named: "Edit") { editing = r }
                    .accessibilityAction(named: r.paused ? "Resume" : "Pause") { PhoneRoutines.shared.pause(r.id, !r.paused) }
                    .accessibilityAction(named: "Forget") { PhoneRoutines.shared.forget(r.id) }
                    .accessibilityIdentifier("memoryRoutine")
                }
            } header: {
                Text("Your routines").foregroundStyle(.amikaText)
            }
            .accessibilityIdentifier("memoryRoutines")
            .sheet(item: $editing) { r in
                RoutineEditSheet(routine: r) { PhoneRoutines.shared.update($0) }
            }
        }
    }
}

/// Edit one routine: its name, days, and each step's words and time; a step can be taken out (one is always kept).
struct RoutineEditSheet: View {
    @State var routine: Routine
    /// As it was when the sheet opened: RoutineEdit reads a changed step again.
    let was: Routine
    let save: (Routine) -> Void

    init(routine: Routine, save: @escaping (Routine) -> Void) {
        _routine = State(initialValue: routine)
        (was, self.save) = (routine, save)
    }

    @Environment(\.dismiss) private var dismiss

    private static let dayLetters = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        NavigationStack {
            Form {
                Section(amika: "Name") {
                    TextField("Name", text: $routine.name)
                        .accessibilityIdentifier("routineEditName")
                }
                Section(amika: "Days") {
                    HStack {
                        ForEach(1...7, id: \.self) { day in
                            let on = routine.days.contains(day)
                            Button(Self.dayLetters[day - 1]) { toggle(day) }
                                .buttonStyle(.bordered)
                                .tint(on ? .accentColor : .secondary)
                                .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                                .accessibilityValue(on ? "On" : "Off")
                        }
                    }
                }
                Section(amika: "Alarm") {
                    Toggle("Alarm", isOn: Binding(
                        get: { routine.alarm != nil },
                        set: { on in
                            routine.alarm = on ? RoutineAlarm(hour: routine.start?.hour ?? 7, minute: routine.start?.minute ?? 0, turnId: nil) : nil
                            if on { routine.alarmOffered = true }
                        }))
                        .accessibilityIdentifier("routineEditAlarm")
                        .disabled(!RoutineEdit.mayRing(routine, was: was) && routine.alarm == nil)
                    if !RoutineEdit.mayRing(routine, was: was) {
                        Text("I only set alarms for steps I know, like a run or lunch.")
                            .amikaFont(AmikaType.phoneCaption)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let a = routine.alarm {
                        DatePicker("Time", selection: Binding(
                            get: { Self.time(a.hour, a.minute) },
                            set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                                   routine.alarm = RoutineAlarm(hour: c.hour ?? a.hour, minute: c.minute ?? a.minute,
                                                                turnId: a.turnId, skips: a.skips) }),
                                   displayedComponents: .hourAndMinute)
                    }
                }
                Section(amika: "Steps") {
                    ForEach($routine.steps) { $step in
                        VStack(alignment: .leading) {
                            TextField("Step", text: $step.label)
                            Toggle("At a set time", isOn: Binding(
                                get: { step.hour != nil },
                                set: { step.hour = $0 ? (step.hour ?? 7) : nil; if !$0 { step.minute = nil } }))
                            if step.hour != nil {
                                DatePicker("Time", selection: Binding(
                                    get: { Self.time(step.hour ?? 7, step.minute ?? 0) },
                                    set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                                           step.hour = c.hour; step.minute = c.minute }),
                                           displayedComponents: .hourAndMinute)
                            }
                        }
                    }
                    .onDelete { offsets in
                        guard routine.steps.count - offsets.count >= 1 else { return }
                        routine.steps.remove(atOffsets: offsets)
                    }
                }
            }
            .navigationTitle("Edit routine")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save(routine)  // cleaned as it is kept (PhoneRoutines.update)
                        dismiss()
                    }
                    .accessibilityIdentifier("routineEditSave")
                }
            }
        }
    }

    private func toggle(_ day: Int) {
        if routine.days.contains(day) {
            guard routine.days.count > 1 else { return }  // a routine runs on one day at least
            routine.days.removeAll { $0 == day }
        } else {
            routine.days = (routine.days + [day]).sorted()
        }
    }

    private static func time(_ hour: Int, _ minute: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date(timeIntervalSince1970: 0)) ?? Date(timeIntervalSince1970: 0)
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
