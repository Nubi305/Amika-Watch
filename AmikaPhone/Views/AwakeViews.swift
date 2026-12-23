// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// docs/briefs/awake-2.md: Settings for what she does with the app closed, shown on the Place reminders screen. Step 2:
// the one switch for wakes when they move (off by default, R-016), with what it is for in one sentence, what is kept,
// and, when iOS has not allowed it, what to do. Step 3: home and work as she learned them from visits, each with what
// it was learned from (never where), "This is not home" / "This is not work", "Use for reminders" (their tap makes
// it the place reminders' home or work) and "Forget".
import SwiftUI
import AmikaCore

struct AwakeSections: View {
    @State private var on = PhoneMoveWakes.shared.on
    @State private var status = PhoneMoveWakes.shared.status
    @State private var asking = false
    @State private var home = PhoneWhereabouts.learnedHome
    @State private var work = PhoneWhereabouts.learnedWork
    /// The place reminders' screen shows home and work as set: told when "Use for reminders" changed one.
    var changed: () -> Void = {}

    private func reload() {
        home = PhoneWhereabouts.learnedHome
        work = PhoneWhereabouts.learnedWork
    }

    var body: some View {
        Section {
            Toggle(MoveWakes.title, isOn: Binding(get: { on }, set: { value in
                on = value
                asking = true
                Task {
                    await PhoneMoveWakes.shared.set(value)
                    status = PhoneMoveWakes.shared.status
                    asking = false
                }
            }))
            .disabled(asking)
            .accessibilityIdentifier("awake.moveWakes")
            if let status {
                Text(status)
                    .font(.footnote)
                    .foregroundStyle(.amikaText)
                    .accessibilityIdentifier("awake.moveWakes.status")
            }
        } header: {
            Text("With the app closed")
                .foregroundStyle(.amikaText)
        } footer: {
            Text(MoveWakes.purpose + " " + MoveWakes.keeps)
                .foregroundStyle(.amikaText)
        }
        if on || home != nil || work != nil {
            Section {
                if home == nil && work == nil {
                    Text(PlaceBaselines.nothingYet)
                        .foregroundStyle(.amikaText)
                        .accessibilityIdentifier("awake.learned.none")
                }
                if let home, let book = PhoneWhereabouts.kept.baselines {
                    LearnedPlaceRow(line: PlaceBaselines.homeLine(nights: book.nights(home, now: Date(), calendar: .current)),
                                    notThis: "This is not home", key: "home",
                                    use: { PhonePlaceReminders.shared.setAnchor(.home, PlaceSpot(name: "Home", latitude: home.latitude, longitude: home.longitude)); changed() },
                                    not: { PhoneWhereabouts.change { $0.notHome(home.id) }; reload() },
                                    forget: { PhoneWhereabouts.forget(home.id); reload() })
                }
                if let work, let book = PhoneWhereabouts.kept.baselines {
                    LearnedPlaceRow(line: PlaceBaselines.workLine(days: book.workdays(work, now: Date(), calendar: .current)),
                                    notThis: "This is not work", key: "work",
                                    use: { PhonePlaceReminders.shared.setAnchor(.work, PlaceSpot(name: "Work", latitude: work.latitude, longitude: work.longitude)); changed() },
                                    not: { PhoneWhereabouts.change { $0.notWork(work.id) }; reload() },
                                    forget: { PhoneWhereabouts.forget(work.id); reload() })
                }
            } header: {
                Text("Home and work, as she learned them")
                    .foregroundStyle(.amikaText)
            } footer: {
                Text("Learned on this iPhone from where you sleep and spend weekdays; kept only here. " + PlaceBaselines.coarse)
                    .foregroundStyle(.amikaText)
            }
            .onAppear { reload() }
        }
    }
}

/// One learned place: what it was learned from, and the three things they can do about it.
private struct LearnedPlaceRow: View {
    let line: String
    let notThis: String
    let key: String
    let use: () -> Void
    let not: () -> Void
    let forget: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(line).foregroundStyle(.amikaText)
            HStack {
                Button("Use for reminders", action: use)
                    .accessibilityIdentifier("awake.learned.\(key).use")
                Spacer()
                Button(notThis, action: not)
                    .accessibilityIdentifier("awake.learned.\(key).not")
                Spacer()
                Button("Forget", role: .destructive, action: forget)
                    .accessibilityIdentifier("awake.learned.\(key).forget")
            }
            .buttonStyle(.borderless)
            .font(.footnote)
        }
    }
}
