// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// UI-test builds only (DEBUG and `-AmikaStallWatch`): a main-thread watchdog for the Streaming hang (watch-ui-green,
// runs 47045202376 attempts 1 and 2: "process main thread busy for 30.0s" while her streamed reply came in).
// A background thread pings the main queue every 250 ms. When main has not answered for over 1 s it logs a WATCH-STALL
// line: how long, and what the app was doing at main's last answer (face state, which face player, the stream, the
// TimelineView intervals in use). Lines go to the unified log (category "stall", all .public: states and numbers only);
// CI reads them with `simctl spawn log show` after the UI tests.
import Foundation
import os
import AmikaCore

final class MainStallWatch: @unchecked Sendable {
    static let shared = MainStallWatch()
    private static let log = Logger(subsystem: AmikaLog.subsystem, category: "stall")

    private let lock = NSLock()
    private var lastAnswer = Date()
    private var context = "not sampled yet"
    private var started = false

    static var enabled: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-AmikaStallWatch")
        #else
        false
        #endif
    }

    /// `describe` runs on main at each answer: what the app is doing, in states and numbers.
    @MainActor
    func start(describe: @escaping @MainActor @Sendable () -> String) {
        guard Self.enabled, !started else { return }
        started = true
        Self.log.notice("WATCH-STALL watch started")
        let thread = Thread { [self] in
            var reportedUpTo: TimeInterval = 0  // seconds of the current stall already reported
            while true {
                Thread.sleep(forTimeInterval: 0.25)
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        let now = describe()
                        self.lock.withLock {
                            self.lastAnswer = Date()
                            self.context = now
                        }
                    }
                }
                let (answered, ctx) = lock.withLock { (lastAnswer, context) }
                let late = Date().timeIntervalSince(answered)
                if late > 1 {
                    // Report at 1 s, 2 s, 4 s, 8 s ... while it lasts.
                    if late >= max(1, reportedUpTo * 2) {
                        reportedUpTo = late
                        Self.log.error("WATCH-STALL main has not answered for \(late, format: .fixed(precision: 1), privacy: .public) s; at its last answer: \(ctx, privacy: .public)")
                    }
                } else if reportedUpTo > 0 {
                    Self.log.error("WATCH-STALL ended: main was blocked for at least \(reportedUpTo, format: .fixed(precision: 1), privacy: .public) s; now: \(ctx, privacy: .public)")
                    reportedUpTo = 0
                }
            }
        }
        thread.name = "MainStallWatch"
        thread.qualityOfService = .userInteractive
        thread.start()
    }
}

extension WatchViewModel {
    /// The watchdog's line: states and numbers only (no text she or the user wrote).
    @MainActor
    func stallContext() -> String {
        let state = petState
        let speaking = VoiceMouth.shared.speaking
        let conditions = AliveEnvironment.conditions(reduceMotion: false, luminanceReduced: false)
        let alive = AliveDirector.frameInterval(state: state, speaking: speaking, conditions: conditions)
        let player = AliveArtLibrary.shared.art != nil ? "AliveSpritePlayer" : "AmikaFace/PNG"
        let talkCase: String = switch talk.state {  // the case only: speaking and replay carry her words
        case .idle: "idle"
        case .listening: "listening"
        case .thinking(_, let slow): slow ? "thinking(slow)" : "thinking"
        case .speaking(_, let fallback): fallback ? "speaking(fallback)" : "speaking"
        case .replayOffered: "replayOffered"
        case .failed: "failed"
        case .paused: "paused"
        }
        let fmt = { (t: TimeInterval?) in t.map { String(format: "%.3f", $0) } ?? "paused" }
        return "face=\(state) player=\(player) speaking=\(speaking) talk=\(talkCase)"
            + " stream: open=\(!streaming.isFinal && !streaming.isEmpty) final=\(streaming.isFinal) chars=\(streaming.text.count)"
            + " intervals: alive=\(fmt(alive)) aliveDebug=\(fmt(AliveDebug.interval(alive))) amikaFace=\(fmt(1.0 / 30))"
            + " pngFace=0.050 streamBlink=\(fmt(streaming.isFinal ? nil : StreamingText.blinkPeriod / 2))"
    }
}
