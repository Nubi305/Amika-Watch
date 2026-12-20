// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// docs/briefs/place-remind.md item 3: the fallback when region monitoring is unreliable. A Shortcuts personal
// automation ("When I Arrive" or "When I Leave" at a place) runs this, and the place reminders set for that place
// ring now (PlaceReminders.imHere): "home", "work", or the place's name as she said it. Settings explains how
// (PlaceReminders.shortcutsHelp). It sets nothing and reads nothing of their location; AGENT.md's places.remind off
// rings nothing.
// NOT MEASURED: the automation running it on a real iPhone, locked or not.
import AppIntents
import Foundation
import AmikaCore

struct ImHereAmikaIntent: AppIntent {
    static var title: LocalizedStringResource { "I'm Here" }
    static var description: IntentDescription {
        IntentDescription("Tells Amika you arrived at or left a place, so its place reminders ring. Use it in a Shortcuts automation: When I Arrive or When I Leave.")
    }
    static var supportedModes: IntentModes { [.background] }

    @Parameter(title: "Place", description: "home, work, or the place's name as Amika said it",
               requestValueDialog: "Which place? Home, work, or the place's name.")
    var place: String

    @Parameter(title: "Leaving", description: "On for When I Leave, off for When I Arrive", default: false)
    var leaving: Bool

    init() {}

    init(place: String, leaving: Bool) {
        self.place = place
        self.leaving = leaving
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: await PhonePlaceReminders.shared.imHere(place, leaving: leaving))
    }
}
