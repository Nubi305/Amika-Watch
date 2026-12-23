// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
//
// her-morning step 5: Amika's Focus filter. In Settings, Focus, a Focus, Add Filter, the person picks how much she speaks
// first while it is on (AmikaCore FocusVoice). iOS runs this when the Focus starts, and with the default (everything)
// when it ends. iOS never says which Focus is on, and nothing here asks. Not measured on a device.
import AppIntents
import Foundation
import AmikaCore

enum HerFocusVoice: String, AppEnum {
    case all, remindersOnly, nothing

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "How much Amika speaks first" }
    static var caseDisplayRepresentations: [HerFocusVoice: DisplayRepresentation] {
        [.all: "Everything", .remindersOnly: "Only what you asked for", .nothing: "Nothing"]
    }

    var voice: FocusVoice {
        switch self {
        case .all: .all
        case .remindersOnly: .remindersOnly
        case .nothing: .nothing
        }
    }
}

struct HerFocusFilter: SetFocusFilterIntent {
    static var title: LocalizedStringResource { "How Much Amika Speaks First" }
    static var description: IntentDescription? {
        IntentDescription("Choose what Amika may start while this Focus is on. Alarms and reminders you set always come through.")
    }

    @Parameter(title: "Amika may start", default: .all)
    var speaks: HerFocusVoice

    var displayRepresentation: DisplayRepresentation {
        switch speaks {
        case .all: DisplayRepresentation(title: "Amika may start", subtitle: "Everything")
        case .remindersOnly: DisplayRepresentation(title: "Amika may start", subtitle: "Only what you asked for")
        case .nothing: DisplayRepresentation(title: "Amika may start", subtitle: "Nothing")
        }
    }

    /// iOS holds back a notification of hers whose criteria this Focus names. One with none (the check-in, a reminder
    /// they set) always passes.
    var appContext: FocusFilterAppContext {
        FocusFilterAppContext(notificationFilterPredicate: NSPredicate(format: "NOT (SELF IN %@)", speaks.voice.held))
    }

    /// The filter in force now, read when the app comes to the front; iOS has none to give: everything.
    @MainActor
    static func readNow() async {
        let now = (try? await Self.current)?.speaks.voice ?? .all
        if now != PhoneProactive.focus { PhoneProactive.focus = now }
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        PhoneProactive.focus = speaks.voice
        return .result()
    }
}
