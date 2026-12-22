// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// crash-shield on the Watch (docs/briefs/crash-shield.md step 7): the same AmikaCore CrashShield as the iPhone's
// (Shared/AppCrashShield.swift): breadcrumbs, the bad-ending check, Safe Mode and the guards. The running marker
// follows the scene (WatchResilience.sceneChanged): WKApplication must not be touched from App.init, and a launch into
// the background (a refresh, a WatchConnectivity wake) must not count, so a crash before the first scene is not seen
// here (said, not hidden). Its reports go to the iPhone only when the person taps Send to iPhone (WatchResilience).
import Foundation
import AmikaCore

@MainActor
enum WatchCrashShield {
    /// AmikaWatchApp.init, first.
    static func start() {
        // KSCrash next to the shield (local-only, NativeCrashCatcher; its folder is the shield's, so the shield is made
        // just before): its handlers catch a crash in anything made after this line.
        NativeCrashCatcher.install(shieldFolder: AppCrashShield.folder)
        let shield = AppCrashShield.shared
        AliveArtLibrary.shield = ArtPackShield(
            allows: { AppCrashShield.allows(.artPack) },
            begin: { AppCrashShield.shared.begin(.artPack) },
            end: { AppCrashShield.shared.end(.artPack) })
        shield.breadcrumbs.screen(.watchFace)
        shield.breadcrumbs.thermal(ProcessInfo.processInfo.thermalState.rawValue)
        // The heartbeat (re-review: a long session whose last breadcrumb was its first second counted as "early"):
        // every 5 s on the main run loop while the app runs; the ledger writes only while in front, and less often
        // after two minutes. A suspended app's timer does not fire, and that is right.
        Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { @Sendable _ in
            let shield = AppCrashShield.shared
            shield.ledger.heartbeat(secondsSinceLaunch: shield.breadcrumbs.now)
        }
        // What KSCrash recorded about the last run (off the main thread): the cause on the report the Watch offers to
        // send to the iPhone (it goes in the report, AppCrashShield.shared.offer, read when the person taps Send).
        NativeCrashCatcher.readAndAttach { _ in }
        #if DEBUG
        NativeCrashCatcher.forceTestCrashIfAsked()
        #endif
    }
}
