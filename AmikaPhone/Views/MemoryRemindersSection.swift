// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// ways-in step 1 (docs/briefs/ways-in.md): the reminders she set, in the memory view, each opening a screen of its own.
// That screen is tagged with the reminder's entity (NSUserActivity.appEntityIdentifier, ReminderEntity), so Siri knows
// what is on screen: "remind me about this tomorrow at 9" runs RemindAgainIntent with this reminder. Only what the
// ledger on this iPhone holds; Delete All empties it. NOT MEASURED: Siri's onscreen awareness on a real iPhone.
import AppIntents
import SwiftUI
import AmikaCore

struct MemoryRemindersSection: View {
    @Environment(\.amikaPalette) var palette

    /// UI tests (SiriToolsUITests): `-AmikaUITestReminder` lists one made-up reminder, as her hands would have booked it
    /// (one booked in the simulator waits on its notification permission). DEBUG simulator builds only.
    static var uiTestReminder: ReminderEntity? {
        #if DEBUG && targetEnvironment(simulator)
        guard ProcessInfo.processInfo.arguments.contains("-AmikaUITestReminder") else { return nil }
        return ReminderEntity(HandsBooking(id: "ui-test-reminder", kind: .reminder, fireAt: 1_800_000_000, text: "water the ferns"))
        #else
        return nil
        #endif
    }

    var body: some View {
        // Read from her ledger at each draw (PhoneHands is the app's one copy; Delete All empties it).
        let reminders = Self.uiTestReminder.map { [$0] } ?? ReminderEntity.upcoming
        if !reminders.isEmpty {
            Section {
                ForEach(reminders) { reminder in
                    NavigationLink {
                        ReminderDetailView(reminder: reminder)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(reminder.what).amikaFont(AmikaType.phoneBody).foregroundStyle(palette.colors.text)
                            Text(reminder.when.formatted(date: .abbreviated, time: .shortened))
                                .amikaFont(AmikaType.phoneCaption).foregroundStyle(palette.colors.textSecondary)
                        }
                        .frame(minHeight: 44, alignment: .leading)
                    }
                    .listRowBackground(Color(palette.surface))
                    .accessibilityIdentifier("memoryReminder-\(reminder.id)")
                }
            } header: {
                Text("Your reminders").foregroundStyle(palette.colors.text)  // no identifier on the Section: it would replace each row's own
            }
        }
    }
}

/// One reminder's screen: what, when, and how to ask Siri about it.
struct ReminderDetailView: View {
    static let activityType = "app.amika.reminder"
    let reminder: ReminderEntity
    @Environment(\.amikaPalette) var palette

    var body: some View {
        List {
            Section {
                LabeledContent("What", value: reminder.what)
                LabeledContent("When", value: reminder.when.formatted(date: .complete, time: .shortened))
            }
            .listRowBackground(Color(palette.surface))
            Section {
                Text("You can ask Siri to \"remind me about this again tomorrow at 9am\" while this is on screen.")
                    .amikaFont(AmikaType.phoneCaption)
                    .foregroundStyle(palette.colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .navigationTitle("Reminder")
        .accessibilityIdentifier("reminderDetail")
        .userActivity(Self.activityType) { activity in
            activity.title = reminder.what
            activity.appEntityIdentifier = EntityIdentifier(for: reminder)
        }
    }
}
