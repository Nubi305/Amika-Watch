// her-morning step 2: the second road to her nightly pass, for a Shortcuts automation (the charger connected, bedtime)
// when iOS has not granted the background task. The same pass and the same 20-hour gap (AmikaCore MemoryNight): run
// again it tidies nothing twice, and only gets tomorrow's pack ready anew. On iOS 27, built with its SDK, it is a
// LongRunningIntent, so iOS lets it run past 30 seconds; before that it has the 30 seconds every intent has.
// Not measured on a device: when iOS runs the automation, and how long the pass takes. The iOS 27 part is compiled by
// no workflow yet (they build with Xcode 26; docs/briefs/ship-27.md).
import AppIntents
import Foundation
import AmikaCore

struct TidyMemoryIntent: AppIntent {
    static var title: LocalizedStringResource { "Tidy Her Memory" }
    static var description: IntentDescription {
        IntentDescription("Amika tidies her memory and gets tomorrow ready, as she does at night while charging. Safe to run more than once.")
    }
    static var openAppWhenRun: Bool { false }

    func perform() async throws -> some IntentResult {
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) {
            try await performBackgroundTask {
                progress.totalUnitCount = 2
                progress.localizedDescription = "Tidying her memory"
                let done = await MemoryNightTask.pass()
                progress.completedUnitCount = 1
                if done { await PhoneTomorrow.night() }
                progress.completedUnitCount = 2
            }
            return .result()
        }
        #endif
        if await MemoryNightTask.pass() { await PhoneTomorrow.night() }
        return .result()
    }
}

#if compiler(>=6.4)
@available(iOS 27.0, *)
extension TidyMemoryIntent: LongRunningIntent {}
#endif
