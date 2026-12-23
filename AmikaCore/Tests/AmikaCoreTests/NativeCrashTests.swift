import Foundation
import Testing
@testable import AmikaCore

/// crash-shield, native catcher (NativeCrash, D-27808): KSCrash's reports, made up here in its JSON shape (2.6.1:
/// crash.error.type, mach.exception_name, signal.name, nsexception.name, termination_reason, threads[].backtrace),
/// cut to fixed fields and tagged with a pattern. Every time is a made-up number of seconds (R-024).
@Suite("Native crash")
struct NativeCrashTests {
    /// Words that must never reach a report: an exception's reason, a symbol made of them, a thread name.
    private let secret = "Marisol Quintavalle walks past Elmhurst Okafor clinic 4417"

    private func report(type: String, mach: String? = nil, code: String? = nil, signal: String? = nil,
                        exception: String? = nil, reason: String? = nil, termination: String? = nil,
                        frames: [(String, String?)] = []) -> [String: Any] {
        var error: [String: Any] = ["type": type]
        if let mach { error["mach"] = ["exception_name": mach, "code_name": code ?? "0"] }
        if let signal { error["signal"] = ["name": signal, "signal": 5] }
        if let exception, type == "nsexception" { error["nsexception"] = ["name": exception, "reason": reason ?? ""] }
        if let exception, type == "cpp_exception" { error["cpp_exception"] = ["name": exception] }
        if let reason { error["reason"] = reason }
        if let termination { error["termination_reason"] = termination }
        let contents: [[String: Any]] = frames.map { image, symbol in
            var frame: [String: Any] = ["object_name": image, "instruction_addr": 4_295_000_000]
            if let symbol { frame["symbol_name"] = symbol }
            return frame
        }
        let threads: [[String: Any]] = [
            ["crashed": false, "name": secret, "backtrace": ["contents": [["object_name": "libsystem_kernel.dylib"]]]],
            ["crashed": true, "name": secret, "backtrace": ["contents": contents]],
        ]
        return ["report": ["id": "made-up"], "crash": ["error": error, "threads": threads],
                "user": ["note": secret], "system": ["CFBundleName": "Amika"]]
    }

    private func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("native-crash-\(UUID().uuidString)", isDirectory: true)
    }

    private func launch(_ dir: URL, now: Double = 1_800_000_000) -> CrashShield {
        CrashShield(folder: dir, app: "iPhone", version: "1.5", build: "41", device: "iPhone18,2", os: "iOS 27.2.1",
                    now: now, clock: { 1000 })
    }

    // MARK: - patterns

    @Test func theIsolationTrapIsToldApartFromOtherSwiftTraps() throws {
        // F-crash-27800: a MainActor closure run on a background queue traps in dispatch_assert_queue_fail.
        let trap = try #require(NativeCrash(report: report(type: "mach", mach: "EXC_BREAKPOINT", signal: "SIGTRAP", frames: [
            ("libdispatch.dylib", "_dispatch_assert_queue_fail"), ("libdispatch.dylib", "dispatch_assert_queue"),
            ("libswift_Concurrency.dylib", "swift_task_isCurrentExecutorImpl"), ("AmikaPhone", "$s10AmikaPhone4TurnC3runyyF"),
        ])))
        #expect(trap.pattern == .isolationTrap)
        let swift = try #require(NativeCrash(report: report(type: "mach", mach: "EXC_BREAKPOINT", signal: "SIGTRAP", frames: [
            ("libswiftCore.dylib", "$ss18_fatalErrorMessage"), ("AmikaPhone", "$s10AmikaPhone4TurnC3runyyF"),
        ])))
        #expect(swift.pattern == .swiftRuntime)
        #expect(swift.frames == ["libswiftCore.dylib $ss18_fatalErrorMessage", "AmikaPhone $s10AmikaPhone4TurnC3runyyF"])
    }

    @Test func eachKindOfCrashGetsItsPattern() throws {
        let cases: [([String: Any], NativeCrash.Pattern)] = [
            (report(type: "mach", mach: "EXC_BAD_ACCESS", code: "KERN_INVALID_ADDRESS", signal: "SIGSEGV"), .badAccess),
            (report(type: "signal", signal: "SIGBUS"), .badAccess),
            (report(type: "signal", signal: "SIGILL"), .swiftRuntime),
            (report(type: "mach", mach: "EXC_BAD_INSTRUCTION", signal: "SIGILL"), .swiftRuntime),
            (report(type: "signal", signal: "SIGABRT"), .abort),
            (report(type: "cpp_exception", signal: "SIGABRT", exception: "std::runtime_error"), .cppException),
            (report(type: "nsexception", signal: "SIGABRT", exception: "NSInvalidArgumentException", reason: secret), .objcException),
            (report(type: "termination", signal: "SIGKILL", termination: "memory_limit"), .memory),
            (report(type: "termination", signal: "SIGKILL", termination: "memory_pressure"), .memory),
            (report(type: "termination", signal: "SIGKILL", termination: "thermal"), .thermal),
            (report(type: "termination", signal: "SIGKILL", termination: "cpu"), .cpu),
            (report(type: "termination", signal: "SIGKILL", termination: "low_battery"), .lowBattery),
            (report(type: "signal", signal: "SIGPIPE"), .other),
        ]
        for (dict, pattern) in cases {
            #expect(NativeCrash(report: dict)?.pattern == pattern)
        }
    }

    @Test func endingsThatSayNothingAreNotReports() {
        // An unexplained end is what every suspended app killed in the background looks like: the shield's own ledger
        // decides whether it matters, not this.
        for reason in ["unexplained", "clean", "reboot", "os_upgrade", "app_upgrade"] {
            #expect(NativeCrash(report: report(type: "termination", signal: "SIGKILL", termination: reason)) == nil)
        }
        #expect(NativeCrash(report: ["report": ["id": "x"]]) == nil)
        #expect(NativeCrash(report: [:]) == nil)
    }

    @Test func noPersonalTextReachesTheReport() throws {
        // The reason, the thread names and the user section are never read; a symbol spelled from the words loses its
        // spaces and quotes (real symbols come from dladdr: names of code).
        let native = try #require(NativeCrash(report: report(
            type: "nsexception", signal: "SIGABRT", exception: "NSInvalidArgumentException", reason: secret,
            frames: [("CoreFoundation", "__exceptionPreprocess"), ("AmikaPhone", "said: \"\(secret)\"\n")])))
        let made = ShieldReport(id: "p-1", app: "iPhone", kind: .crash, version: "1.5", build: "41", device: "iPhone18,2",
                                os: "iOS 27.2.1", madeAt: 1_800_000_000, native: native)
        let text = made.text
        #expect(!text.contains(secret))
        #expect(!text.contains("\""))
        #expect(!text.contains("said:\n"))
        #expect(text.contains("Cause: an error inside a system framework (objc_exception)"))
        #expect(text.contains("NSInvalidArgumentException"))
        let encoded = String(data: try JSONEncoder().encode(made), encoding: .utf8) ?? ""
        #expect(!encoded.contains(secret))
        #expect(native.frames == ["CoreFoundation __exceptionPreprocess", "AmikaPhone <hidden>"])
        #expect(native.exception == "NSInvalidArgumentException" && native.signal == "SIGABRT")
    }

    /// Text planted as a name, as it was said and as it reads with its spaces and signs taken out: gone whole, from the
    /// symbol, the image and the exception's type alike (review-58).
    @Test(arguments: [
        "she said her sister Marisol is sick", "shesaidhersisterMarisolissick", "she_said her sister",
        "1 (305) 555-0142", "1(305)555-0142", "+13055550142", "call_305_555_0142", "call3055550142", "tel<305:555:0142>", "objc_msgSend$a305,555,0142", 
        "Users_marisolq_Library", "UsersMarisolDocuments",
        "marisol.q@example.com", "marisol.qexample.com", "marisol.q.example.com",
        "/Users/marisolq/Library/Caches", "UsersmarisolqLibraryCaches", "file:///Users/marisolq", "C:marisolq",
        "0F1E2D3C-4B5A-6978-8796-A5B4C3D2E1F0", "turn_0F1E2D3C-4B5A-6978-8796-A5B4C3D2E1F0_end",
        "turn_0F1E2D3C_4B5A_6978_8796_A5B4C3D2E1F0_end", "turn_0123456789abcdef0123456789abcdef_end",
        "00008150-001A2B3C4D5E6F70", "10.0.0.17", "host_10.0.0.17_x", "Marisol\u{2019}s iPhone", "Marisol, sick", "\"Marisol\"",
    ])
    func textGluedIntoANameIsHidden(_ planted: String) throws {
        #expect(NativeCrash.identifier(planted, limit: 100) == NativeCrash.hidden)
        #expect(NativeCrash.imageName(planted) == NativeCrash.hidden)
        let native = try #require(NativeCrash(report: report(type: "cpp_exception", signal: "SIGABRT", exception: planted, frames: [
            (planted, "main"), ("AmikaPhone", planted), (planted, planted),
        ])))
        #expect(native.exception == NativeCrash.hidden)
        #expect(native.frames.allSatisfy { frame in !frame.contains(planted) })
        let made = ShieldReport(id: "p-1", app: "iPhone", kind: .crash, version: "1.5", build: "41", device: "iPhone18,2",
                                os: "iOS 27.2.1", madeAt: 1_800_000_000, native: native)
        let text = made.text.lowercased()
        for piece in ["marisol", "sister", "305", "example", "4b5a", "89abcdef", "001a2b3c", "10.0.0"] {
            #expect(!text.contains(piece))
        }
    }

    @Test func onlyAnImageMayHaveALongRunAfterLib() {
        #expect(NativeCrash.identifier("libshesaidhersisterMarisolissick", limit: 100) == NativeCrash.hidden)
    }

    /// A crafted name (a corrupt file, the wire) must not hold the launch: 90 `<` once meant 2^90 ways to try.
    @Test func aCraftedNameIsReadInNoTime() {
        let started = DispatchTime.now().uptimeNanoseconds
        for unit in ["<", "a<", "::a", "<a>", "a_", "[", "33_0", "-_"] {
            for tail in ["!", " x", ""] {
                _ = NativeCrash.identifier("a" + String(repeating: unit, count: 1300) + tail, limit: 100)
                _ = NativeCrash.identifier("a" + String(repeating: unit, count: 30) + tail, limit: 100)
                _ = NativeCrash.imageName("a" + String(repeating: unit, count: 14) + tail)
            }
        }
        #expect(Double(DispatchTime.now().uptimeNanoseconds - started) / 1e9 < 60)
        #expect(NativeCrash.identifier("Array<Array<Array<int>>>", limit: 100) == "Array<Array<Array<int>>>")
    }

    /// Names real stacks hold: kept whole, and kept the same when cut again on the other device.
    @Test(arguments: [
        "main", "start", "abort", "__exceptionPreprocess", "_dispatch_assert_queue_fail", "mach_msg2_trap", "__pthread_kill",
        "UIApplicationMain", "CFRunLoopRunSpecific", "_objc_retain_x19", "OUTLINED_FUNCTION_12", "swift_task_isCurrentExecutorImpl",
        "$s10AmikaPhone4ChatV4bodyQrvg", "$ss18_fatalErrorMessage__4file4line5flagss5NeverOs12StaticStringV_SSAHSus6UInt32VtF",
        "$s10AmikaPhone4Turn33_0123456789ABCDEF0123456789ABCDEFLLC", "$s7SwiftUI4ViewPAAE4bodyyQrvgTY0_.resume.0",
        "_ZN5llama13llama_context6decodeERK11llama_batch", "_ZNSt3__16vectorIfNS_9allocatorIfEEE9push_backEOf.cold.1",
        "___ZN12_GLOBAL__N_14readEv_block_invoke.42", "ggml_metal_graph_compute",
        "objc_msgSend$initWithFrame:style:", "DYLD-STUB$$objc_release", "<redacted>", "<deduplicated_symbol>",
        "std::runtime_error", "std::__1::system_error", "nlohmann::json_abi_v3_11_3::detail::type_error", "a::B<char,int>",
        "NSInvalidArgumentException", "KERN_INVALID_ADDRESS", "EXC_BAD_ACCESS", "0",
    ])
    func namesOfCodeAreKept(_ name: String) {
        #expect(NativeCrash.identifier(name, limit: 100) == name)
    }

    @Test func objectiveCNamesKeepTheirPartsAndSurviveASecondCut() {
        let names = [("-[UIView layoutSubviews]", "-[UIView.layoutSubviews]"),
                     ("+[NSThread(Extras) _run:with:]", "+[NSThread(Extras)._run:with:]"),
                     ("__42-[UIView setFrame:]_block_invoke_2", "__42-[UIView.setFrame:]_block_invoke_2"),
                     ("-[UIView layout].cold.1", "-[UIView.layout].cold.1")]
        for (raw, kept) in names {
            #expect(NativeCrash.identifier(raw, limit: 100) == kept)
            #expect(NativeCrash.identifier(kept, limit: 100) == kept)
        }
        #expect(NativeCrash.identifier("ggml_compute.llvm.1234567890123456789", limit: 100) == "ggml_compute")
        // A long name loses its end, and what is left still passes: a private type's hash, a suffix, a selector.
        for long in ["$s10AmikaPhone" + String(repeating: "4Turn", count: 14) + "33_0123456789ABCDEF0123456789ABCDEFLLC4bodyyF",
                     "_ZN5llama" + String(repeating: "4Read", count: 30) + "Ev.cold.1",
                     "-[UIViewController " + String(repeating: "setPart:", count: 20) + "]"] {
            let cut = NativeCrash.identifier(long, limit: 100)
            #expect(cut.count == 100 && cut != NativeCrash.hidden)
            #expect(NativeCrash.identifier(cut, limit: 100) == cut)
        }
        // A block in a method with a long name (FrontBoardServices, seen hidden in Compile run 50966845757), cut anywhere.
        let block = "__92-[FBSScene _callOutQueue_didCreateWithTransitionContext:alternativeCreationCallout:completion:]_block_invoke_2.cold.1"
        for limit in 12...block.count {
            let cut = NativeCrash.identifier(block, limit: limit)
            #expect(cut.hasPrefix("__92-[FBS") && NativeCrash.identifier(cut, limit: limit) == cut)
        }
        #expect(NativeCrash.identifier(block, limit: 100).hasSuffix("completion:]"))
        #expect(NativeCrash.identifier("she said " + String(repeating: "x", count: 200), limit: 100) == NativeCrash.hidden)
    }

    @Test(arguments: ["UIKitCore", "libsystem_kernel.dylib", "libc++.1.dylib", "libicucore.A.dylib", "AmikaPhone.debug.dylib", "dyld",
                      "libsystem_networkextension.dylib", "libobjc-trampolines.dylib", "libswift_Concurrency.dylib", "Amika", "unknown"])
    func imagesAreKept(_ image: String) {
        #expect(NativeCrash.imageName(image) == image)
        #expect(NativeCrash.cleanFrame("\(image) main +0x1f") == "\(image) main +0x1f")
    }

    @Test func theStackIsCutToThirtyFrames() throws {
        let frames = (0..<80).map { ("AmikaPhone", Optional("$s10AmikaPhone1fyyF\($0)")) }
        let native = try #require(NativeCrash(report: report(type: "signal", signal: "SIGSEGV", frames: frames)))
        #expect(native.frames.count == NativeCrash.frameLimit)
        #expect(native.lines.contains("0 AmikaPhone $s10AmikaPhone1fyyF0"))
    }

    // MARK: - the card's report

    @Test func aCrashReportGivesTheCardItsCause() throws {
        let dir = folder()
        RunLedger.seedDiedInFront(folder: dir, build: "41", streak: 0)
        let shield = launch(dir)
        let offer = try #require(shield.offer)
        #expect(offer.native == nil)
        let native = try #require(NativeCrash(report: report(type: "termination", signal: "SIGKILL", termination: "memory_limit")))
        let updated = try #require(shield.attachNative([native], now: 1_800_000_001))
        #expect(updated.id == offer.id)
        #expect(shield.offer?.native?.pattern == .memory)
        #expect(shield.offer?.summary.hasSuffix("Cause: a memory problem: the system closed her for using too much.") == true)
        // Kept on the shelf the same way: Crashes and Hangs shows it after the card is gone.
        shield.answeredOffer()
        #expect(shield.shelf.all().first { $0.id == offer.id }?.native?.pattern == .memory)
        // A real crash outranks a kill worked out at launch.
        let segv = try #require(NativeCrash(report: report(type: "mach", mach: "EXC_BAD_ACCESS", signal: "SIGSEGV")))
        #expect(NativeCrash.cause(reports: [native, segv], ending: nil)?.pattern == .badAccess)
    }

    @Test func theCauseStillReachesTheShelfWhenTheCardWasAnsweredFirst() throws {
        let dir = folder()
        RunLedger.seedDiedInFront(folder: dir, build: "41", streak: 0)
        let shield = launch(dir)
        let offer = try #require(shield.offer)
        shield.answeredOffer()  // Not now, before KSCrash's reports were read
        let native = try #require(NativeCrash(report: report(type: "termination", signal: "SIGKILL", termination: "memory_limit")))
        let updated = try #require(shield.attachNative([native], now: 1_800_000_001))
        #expect(updated.id == offer.id)
        #expect(shield.offer == nil)
        #expect(shield.shelf.all().first { $0.id == offer.id }?.native?.pattern == .memory)
    }

    @Test func aRunThatFrozeIsTheWatchdogsKill() throws {
        let dir = folder()
        let first = launch(dir)
        first.ledger.markLaunching()
        first.cameToFront()
        first.recordHang(seconds: 9, now: 1_800_000_000)  // the last breadcrumb: the hang, then nothing (0x8badf00d)
        let next = launch(dir, now: 1_800_000_100)
        #expect(next.ledger.lastEnding?.froze == true)
        next.attachNative([], now: 1_800_000_101)
        #expect(next.offer?.native?.pattern == .watchdog)
        #expect(next.offer?.summary.contains("she froze") == true)
    }

    @Test func aCrashOutOfSightGoesOnTheShelfWithoutACard() throws {
        let dir = folder()
        let shield = launch(dir)  // no bad ending: the last run was never in front
        #expect(shield.offer == nil)
        let crash = try #require(NativeCrash(report: report(type: "mach", mach: "EXC_BAD_ACCESS", signal: "SIGSEGV")))
        let made = try #require(shield.attachNative([crash], now: 1_800_000_002))
        #expect(shield.offer == nil)
        #expect(shield.shelf.all().first?.id == made.id)
        // A kill out of sight (memory, while suspended) is how iOS ends background apps: not a report.
        let kill = try #require(NativeCrash(report: report(type: "termination", signal: "SIGKILL", termination: "memory_limit")))
        #expect(launch(folder()).attachNative([kill], now: 1_800_000_003) == nil)
    }

    @Test func theCauseCrossesFromTheWatchCleaned() throws {
        var native = NativeCrash(pattern: .badAccess, source: "mach", mach: "EXC_BAD_ACCESS", frames: ["AmikaWatch f"])
        native.frames.append("AmikaWatch \(secret)!\n")  // a field changed after its init: the iPhone cleans it again
        let report = ShieldReport(id: "w-1", app: "Apple Watch", kind: .crash, version: "1.5", build: "41",
                                  device: "Watch7,3", os: "watchOS 27.2", madeAt: 1_800_000_000, native: native)
        var wire = report.wire()
        var tampered = report
        tampered.native?.frames.append("x\(secret)\u{0}")
        wire["report"] = try JSONEncoder().encode(tampered)
        let received = try #require(ShieldReport(wire: wire))
        #expect(received.native?.pattern == .badAccess)
        #expect(received.native?.frames.allSatisfy { !$0.contains("\n") && !$0.contains("\u{0}") && !$0.contains("!") } == true)
    }
}
