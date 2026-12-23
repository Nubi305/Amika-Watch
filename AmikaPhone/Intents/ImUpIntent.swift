// research idea #7: "I'm up", for a Shortcuts automation on waking (an alarm stopped, the Sleep Focus ending, any
// Focus turning off). Her morning line booked for today moves to now, through the proactive gate (PhoneMorningTrigger);
// with none booked, one is made from the day when it holds something. Nothing opens. The steps to set it up are in
// Settings, Moments (WakeGuideScreen). Not measured on a device: when iOS runs the automation.
import AppIntents
import Foundation
import AmikaCore

struct ImUpIntent: AppIntent {
    static var title: LocalizedStringResource { "I'm Up" }
    static var description: IntentDescription {
        IntentDescription("Tells Amika you're awake, so her morning greeting comes now instead of at its set time.")
    }
    static var openAppWhenRun: Bool { false }

    @MainActor
    func perform() async throws -> some IntentResult {
        let settings = PhoneIntentDoor.model?.settings ?? AmikaSettings()
        await PhoneMorningTrigger.happened(.woke(Date()), settings: settings)
        return .result()
    }
}
