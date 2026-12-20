// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// ways-in step 1 (docs/briefs/ways-in.md): her actions as App Intents Siri can choose and fill from what was said,
// beyond the fixed phrases: add a reminder, set a timer (here), ask, check today and add to a list (AskTellIntents).
// Every value Siri fills is a guess until perform() reads it again: IntentDoor.plan composes the turn from a closed
// form and checks it with the hands' own grammar, and a reminder entity is looked up again in her own ledger by its id
// (never the title Siri passes). Each runs one turn through the one door, so the crisis screen sees it first and
// AGENT.md's switches decide what her hands may do, exactly as in the app. Results show as snippet cards.
// Ideas only from siri-ai-sample (MIT) and Open Habit (MIT), no code (R-017).
// NOT MEASURED: which intent Siri chooses for a spoken request, and the values it fills, on a real iPhone (iOS 27);
// that Spotlight shows her reminders; "remind me about this" on a reminder's screen (docs/LAB.md, ways-in).
import AppIntents
import CoreSpotlight
import SwiftUI
import AmikaCore

struct AddReminderIntent: AppIntent {
    static var title: LocalizedStringResource { "Add a Reminder with Amika" }
    static var description: IntentDescription {
        IntentDescription("Asks Amika to remind you of one thing at a time this week, like stretch at 4pm or call Sam in 20 minutes.")
    }
    /// Books on their iPhone and speaks what she set: unlocked only, as Ask.
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresLocalDeviceAuthentication }
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @Parameter(title: "What", description: "The one thing to be reminded of, in a few words, with no time in it.",
               requestValueDialog: "What should Amika remind you about?")
    var what: String

    @Parameter(title: "When", description: "A time this week: at 4pm, in 20 minutes, tomorrow at 9am or Friday at 7pm.",
               requestValueDialog: "When should Amika remind you?")
    var when: String

    static var parameterSummary: some ParameterSummary { Summary("Remind me \(\.$when) to \(\.$what)") }

    init() {}

    init(what: String, when: String) { (self.what, self.when) = (what, when) }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
        let answer = await PhoneIntentDoor.perform(.addReminder(what: what, when: when)) { try await continueInForeground(nil, alwaysConfirm: false) }
        ReminderIndex.refresh()
        return SiriSnippet.result(answer, title: "Reminder", symbol: "bell.fill")
    }
}

struct SetTimerIntent: AppIntent {
    static var title: LocalizedStringResource { "Set a Timer with Amika" }
    static var description: IntentDescription { IntentDescription("Asks Amika to set one timer, from 1 minute to 24 hours.") }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresLocalDeviceAuthentication }
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    // 1440: IntentDoor.maxTimerMinutes, as a literal (the App Intents metadata needs one; SiriToolsTests checks they match).
    @Parameter(title: "Minutes", description: "How long the timer runs, in whole minutes.",
               inclusiveRange: (1, 1440), requestValueDialog: "How many minutes?")
    var minutes: Int

    static var parameterSummary: some ParameterSummary { Summary("Set a timer for \(\.$minutes) minutes") }

    init() {}

    init(minutes: Int) { self.minutes = minutes }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
        // The range above is Siri's; plan reads the number again (a Shortcut can pass anything).
        let answer = await PhoneIntentDoor.perform(.setTimer(minutes: minutes)) { try await continueInForeground(nil, alwaysConfirm: false) }
        return SiriSnippet.result(answer, title: "Timer", symbol: "timer")
    }
}

/// "Remind me about this again tomorrow at 9am" on a reminder's screen (ReminderDetailView tags it with its entity):
/// the reminder is looked up again by its id in her own ledger, and its own words (not the title Siri saw) are booked
/// again at the new time, through the one door as Add a Reminder.
struct RemindAgainIntent: AppIntent {
    static var title: LocalizedStringResource { "Remind Me About This Again" }
    static var description: IntentDescription {
        IntentDescription("Books another reminder of the same thing at a new time. The first reminder still rings at its own time.")
    }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresLocalDeviceAuthentication }
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @Parameter(title: "Reminder", description: "One of Amika's reminders.")
    var reminder: ReminderEntity

    @Parameter(title: "When", description: "A time this week: at 4pm, in 20 minutes, tomorrow at 9am.",
               requestValueDialog: "When should Amika remind you again?")
    var when: String

    static var parameterSummary: some ParameterSummary { Summary("Remind me about \(\.$reminder) \(\.$when)") }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
        // Looked up again by its id in her ledger (SiriToolRun.reminder): its own words, or "isn't in Amika's list".
        let answer = await PhoneIntentDoor.perform(.remindAgain(reminderId: reminder.id, when: when)) { try await continueInForeground(nil, alwaysConfirm: false) }
        ReminderIndex.refresh()
        let gone = answer.spoken == SiriToolRun.reminderGone
        return SiriSnippet.result(answer, title: "Reminder", symbol: gone ? "bell.slash" : "bell.fill")
    }
}

// MARK: - Her reminders as entities

/// One of her reminders, for Siri, Spotlight and Shortcuts: what it is and when it rings. Only reminders she set
/// and still holds (PhoneHands' ledger, on this iPhone); nothing else of hers is indexed.
struct ReminderEntity: IndexedEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Amika Reminder", numericFormat: "\(placeholder: .int) Amika reminders")
    }
    static var defaultQuery: ReminderQuery { ReminderQuery() }
    /// Said when the reminder Siri named is no longer in her list (it rang, or was cancelled).
    static let gone = SiriToolRun.reminderGone

    var id: String

    /// What Amika will remind you of (Spotlight's title, attributeSet).
    @Property(title: "What")
    var what: String

    /// When the reminder rings.
    @Property(title: "When")
    var when: Date

    init(_ booking: HandsBooking) {
        id = booking.id
        what = booking.text
        when = Date(timeIntervalSince1970: booking.fireAt)
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(what)", subtitle: "\(when.formatted(date: .abbreviated, time: .shortened))",
                              image: .init(systemName: "bell.fill"))
    }

    /// Spotlight's words for it: what and when, nothing more.
    var attributeSet: CSSearchableItemAttributeSet {
        let set = CSSearchableItemAttributeSet()
        set.title = what
        set.contentDescription = "Amika reminder, \(when.formatted(date: .abbreviated, time: .shortened))"
        return set
    }

    /// The reminder with this id, still waiting in her ledger (never one that rang or was cancelled).
    @MainActor
    static func booking(_ id: String) -> HandsBooking? {
        SiriToolRun.reminder(id, in: PhoneHands.shared.ledger.items)
    }

    @MainActor
    static var upcoming: [ReminderEntity] {
        SiriToolRun.upcoming(PhoneHands.shared.ledger.items, now: Date().timeIntervalSince1970).map(ReminderEntity.init)
    }
}

struct ReminderQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [ReminderEntity.ID]) async throws -> [ReminderEntity] {
        identifiers.compactMap { ReminderEntity.booking($0).map(ReminderEntity.init) }
    }

    @MainActor
    func suggestedEntities() async throws -> [ReminderEntity] { ReminderEntity.upcoming }
}

/// Spotlight's copy of her reminders, made again from the ledger: on launch, when the app comes to the front and after
/// a reminder intent. Review-53 MUST 5: the first refresh of each launch empties the app's whole index first (what an
/// earlier run indexed is not in this run's memory), and Delete All empties it (`wipe`), so nothing is left behind.
/// The app indexes nothing else. The changes run one after another, in the order asked.
@MainActor
enum ReminderIndex {
    /// What the index holds, as far as a change that succeeded says (AmikaCore ReminderIndexState): the first change
    /// of a launch, and the first after one failed, clears the whole index.
    private static var state = ReminderIndexState()
    private static var last: Task<Bool, Never>?
    /// Wakes when the soonest reminder rings, so a rung one leaves Spotlight while the app runs (re-review SHOULD 9).
    private static var nextRing: Task<Void, Never>?

    static func refresh() {
        chain {
            let now = ReminderEntity.upcoming
            let plan = state.plan(upcoming: now.map(\.id))
            let index = CSSearchableIndex.default()
            do {
                if plan.clearAll { try await index.deleteAllSearchableItems() }
                if !plan.remove.isEmpty { try await index.deleteAppEntities(identifiedBy: plan.remove, ofType: ReminderEntity.self) }
                if !now.isEmpty { try await index.indexAppEntities(now) }
                state.ran(plan, ok: true)
            } catch {
                state.ran(plan, ok: false)
                AmikaLog.app.info("reminder index: not updated")
            }
            wakeAtNextRing()
            return state.known
        }
    }

    /// Delete All: every reminder of hers out of Spotlight, after whatever change was asked before it. False when the
    /// clear failed: Delete All says so (ReminderIndexState.notCleared), never that it is done.
    @discardableResult
    static func wipe() async -> Bool {
        nextRing?.cancel()
        chain {
            do {
                try await CSSearchableIndex.default().deleteAllSearchableItems()
                state.wiped(ok: true)
            } catch {
                state.wiped(ok: false)
                AmikaLog.app.info("reminder index: not cleared")
            }
            return state.known
        }
        let cleared = await last?.value ?? false
        notClearedLine = cleared ? nil : ReminderIndexState.notCleared
        return cleared
    }

    /// The last Delete All's clear failed: the line its outcome adds (never "done" for what was not removed).
    private(set) static var notClearedLine: String?

    private static func wakeAtNextRing() {
        nextRing?.cancel()
        guard let soonest = ReminderEntity.upcoming.compactMap({ ReminderEntity.booking($0.id)?.fireAt }).min() else { return }
        let wait = max(1, soonest - Date().timeIntervalSince1970 + 1)
        nextRing = Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            refresh()
        }
    }

    private static func chain(_ work: @escaping @MainActor () async -> Bool) {
        let before = last
        last = Task { @MainActor in
            _ = await before?.value
            return await work()
        }
    }
}

// MARK: - Snippet cards

/// An intent's result: the door's answer (PhoneIntentDoor.perform, already shown and opened as it asked) said by Siri
/// and shown as a small card (her line, the kind of action, and the crisis card's own title when the turn was flagged).
@MainActor
enum SiriSnippet {
    static func result(_ answer: IntentAnswer, title: String, symbol: String)
        -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
        let said = answer.spoken
        return .result(value: said, dialog: "\(said)",
                       view: SiriSnippetCard(title: answer.flagged ? CrisisCard.title : title,
                                             symbol: answer.flagged ? "heart.fill" : symbol, line: said))
    }
}

struct SiriSnippetCard: View {
    let title: String
    let symbol: String
    let line: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.title2).foregroundStyle(.tint).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(line).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("siriSnippetCard")
    }
}
