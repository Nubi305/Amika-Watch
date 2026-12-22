// her-messages step 5 (docs/briefs/her-messages.md): "Measure the background limits in the Compile's simulator and say
// what only a device can tell." Only with the launch argument -AmikaUITestBackgroundProbe (HerMessagesUITests): when
// the app goes to the background it holds a background task, as a Reply for Me run would, and records what iOS gives
// it there: the time left (backgroundTimeRemaining), what it may still allocate (os_proc_available_memory, nil on a
// simulator), its footprint, whether Apple's model is there and her mind made, and how long a draft from Apple's model
// took on a made-up message (D-009: nothing of anyone's). The task's expiry, when it comes, records how long the app
// really had. Shown on the Reply for Me screen when the app is back in front (herMessages.bgProbe).
// Written on Linux; compiled by the macOS CI. Not measured: any of it on an iPhone.
import Foundation
import UIKit
import AmikaCore

@MainActor
enum HerMessagesBackgroundProbe {
    static let argument = "-AmikaUITestBackgroundProbe"
    static let key = "amika.herMessages.bgProbe"
    static var on: Bool { ProcessInfo.processInfo.arguments.contains(argument) }
    private static var observer: NSObjectProtocol?
    private static var task: UIBackgroundTaskIdentifier = .invalid

    /// What was recorded, for the screen; nil without the argument.
    static var recorded: String? { on ? (UserDefaults.standard.string(forKey: key) ?? "waiting") : nil }

    static func start() {
        guard on, observer == nil else { return }
        UserDefaults.standard.removeObject(forKey: key)
        observer = NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil,
                                                          queue: .main) { @Sendable _ in
            MainActor.assumeIsolated { HerMessagesBackgroundProbe.entered() }  // the task begins before iOS suspends
        }
    }

    private static func write(_ line: String) { UserDefaults.standard.set(line, forKey: key) }
    private static func append(_ more: String) { write((UserDefaults.standard.string(forKey: key) ?? "") + more) }

    private static func entered() {
        guard task == .invalid else { return }
        let start = Date()
        // iOS calls the expiry on the main thread, and the task must end before it returns.
        task = UIApplication.shared.beginBackgroundTask(withName: "amika.herMessages.probe") { @Sendable in
            MainActor.assumeIsolated {
                append(String(format: " expired=%.1fs", Date().timeIntervalSince(start)))
                UIApplication.shared.endBackgroundTask(task)
                task = .invalid
            }
        }
        let remaining = UIApplication.shared.backgroundTimeRemaining
        let memory = PhonePocket.availableMemory().map { "\($0 / 1_048_576)MB" } ?? "nil"
        let footprint = PhonePocket.footprintMB().map { String(format: "%.0fMB", $0.now) } ?? "nil"
        let mind = PhoneHerMind.shared.textDrafter(inFront: false) != nil
        let apple = "\(LiteAmika().availability)"
        let line = String(format: "remaining=%@ available=%@ footprint=%@ appleModel=%@ herMind=%@",
                          remaining > 1e6 ? "unbounded" : String(format: "%.1fs", remaining), memory, footprint, apple,
                          mind ? "made" : "none")
        write(line)
        Task { @MainActor in
            let t0 = Date()
            let ask = HerMessages.ask(contactName: "Robin", incoming: "are we still on for 7?", personName: "Jamie")  // made up
            let text = await LiteAmika.draftText(instructions: ask.rules, prompt: ask.message)
            append(String(format: " appleDraft=%@ in %.1fs", text == nil ? "none" : "drafted", Date().timeIntervalSince(t0)))
        }
    }
}
