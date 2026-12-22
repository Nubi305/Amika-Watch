import Foundation

// crash-shield, native catcher (D-27808): what KSCrash (2.6.1, MIT, local-only: Shared/NativeCrashCatcher.swift) left
// about the last run, cut to fixed fields with no personal text: the kind of crash, the signal and Mach exception
// names, an exception's NAME (never its reason: a message may quote data), and the crashed thread's frames as image
// and symbol, each only when it has the shape of a code name. Also the out-of-memory, thermal and CPU kills KSCrash works out at the next
// launch (its termination reports), which MetricKit and the shield's own guard do not give.
//
// The pattern says what kind of failure it was, in words the card can use ("a memory problem", "she froze"):
// F-crash-27800's Swift isolation trap, the watchdog's 0x8badf00d kill (the shield's own hang breadcrumb: KSCrash's
// watchdog stays off, for the reason NativeCrashCatcher.swift gives; the freeze probe's samples are FreezeLog.swift), a memory kill, a bad access, a Swift runtime failure, a
// C++ or Objective-C exception. Nothing here is sent anywhere: it rides in the ShieldReport the person sees first.

public struct NativeCrash: Codable, Sendable, Equatable {
    public enum Pattern: String, Codable, Sendable, CaseIterable {
        /// `dispatch_assert_queue_fail` / `swift_task_isCurrentExecutor`: code ran on the wrong thread (F-crash-27800).
        case isolationTrap = "isolation_trap"
        /// The system ended a frozen app (0x8badf00d): its last breadcrumb was the shield's hang.
        case watchdog
        /// Ended for memory (jetsam): KSCrash's memory_limit or memory_pressure.
        case memory
        /// EXC_BAD_ACCESS, SIGSEGV, SIGBUS.
        case badAccess = "bad_access"
        /// A Swift trap (EXC_BREAKPOINT, SIGTRAP, SIGILL): an index out of range, a nil unwrapped, a failed check.
        case swiftRuntime = "swift_runtime"
        case cppException = "cpp_exception"
        case objcException = "objc_exception"
        /// abort(): SIGABRT with no exception behind it.
        case abort
        case thermal
        case cpu
        case lowBattery = "low_battery"
        /// A crash of some other kind.
        case other

        /// For the card: "Cause: a memory problem."
        public var plain: String {
            switch self {
            case .isolationTrap: "code ran on the wrong thread"
            case .watchdog: "she froze, and the system closed her"
            case .memory: "a memory problem: the system closed her for using too much"
            case .badAccess: "a bad memory access"
            case .swiftRuntime: "a failed safety check in the code"
            case .cppException: "an error inside a library"
            case .objcException: "an error inside a system framework"
            case .abort: "the app stopped itself after an error"
            case .thermal: "the device got too hot"
            case .cpu: "she worked the processor too hard"
            case .lowBattery: "the battery was almost empty"
            case .other: "a crash"
            }
        }
    }

    public var pattern: Pattern
    /// "mach", "signal", "nsexception", "cpp_exception", "termination", or "breadcrumbs" (the shield's own hang).
    public var source: String
    /// "SIGSEGV".
    public var signal: String?
    /// "EXC_BAD_ACCESS".
    public var mach: String?
    /// "KERN_INVALID_ADDRESS".
    public var code: String?
    /// The exception's type name ("NSInvalidArgumentException", "std::runtime_error"); never its reason.
    public var exception: String?
    /// KSCrash's termination reason ("memory_limit").
    public var termination: String?
    /// The crashed thread, innermost first: "AmikaPhone $s10AmikaPhone5Model4turnyyF" (image, then symbol).
    public var frames: [String]

    public static let frameLimit = 30

    public init(pattern: Pattern, source: String, signal: String? = nil, mach: String? = nil, code: String? = nil,
                exception: String? = nil, termination: String? = nil, frames: [String] = []) {
        self.pattern = pattern
        self.source = Self.identifier(source, limit: 20)
        self.signal = signal.map { Self.identifier($0, limit: 30) }
        self.mach = mach.map { Self.identifier($0, limit: 40) }
        self.code = code.map { Self.identifier($0, limit: 40) }
        self.exception = exception.map { Self.identifier($0, limit: 80) }
        self.termination = termination.map { Self.identifier($0, limit: 30) }
        self.frames = frames.prefix(Self.frameLimit).map(Self.cleanFrame).filter { !$0.isEmpty }
    }

    /// "image symbol", "image +0x1a2b" or "image symbol +0x1a2b": the image and the symbol each kept only in the shape
    /// of a code name; the offset (in the image, for the dSYM of this build) only when it is one.
    public static func cleanFrame(_ frame: String) -> String {
        var parts = frame.split(separator: " ").map(String.init)
        guard !parts.isEmpty else { return "" }
        let image = parts.removeFirst()
        var offset: String?
        if let last = parts.last, isOffset(last) {
            offset = last
            parts.removeLast()
        }
        // Whatever stands between is one name, spaces and all: a sentence has no code name's shape, and goes whole.
        let symbol = parts.isEmpty ? nil : identifier(parts.joined(separator: " "), limit: 100)
        return [imageName(image), symbol, offset].compactMap { $0 }.joined(separator: " ")
    }

    private static func isOffset(_ text: String) -> Bool {
        guard text.hasPrefix("+0x"), (4...13).contains(text.utf8.count) else { return false }
        return text.utf8.dropFirst(3).allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    /// A frame's line. The app's own code always carries its offset: a Release build's own functions have no name on the
    /// device (the dSYMs are in the archive), and the nearest name found can be a wrong one.
    public static func frame(image: String?, symbol: String?, offset: UInt64?, isOwn: Bool) -> String {
        let where_ = offset.flatMap { isOwn || symbol == nil ? "+0x" + String($0, radix: 16) : nil }
        return [image.map(imageName) ?? "unknown", symbol.map { identifier($0, limit: 100) }, where_]
            .compactMap { $0 }.joined(separator: " ")
    }

    /// What stands in for a name that has not the shape of one.
    public static let hidden = "<hidden>"

    /// The shapes a symbol, an exception's type or a code word can have; anything else is `hidden`, whole. Nothing is
    /// cut out of a name to make it fit: "she said" without its space would pass for one (review-58).
    /// - C, mangled Swift (`$s...`) and mangled C++ (`_ZN...`): letters, digits, `_` and `$`; the last part may be a
    ///   compiler's own (`.cold.1`, `.resume.0`; LLVM's `.llvm.` and its number say nothing, and go);
    /// - a C++ type: `std::__1::system_error`, `detail::error<char,int>`;
    /// - Objective-C, alone or a block in it: `-[UIView(Layout) setFrame:]`, `__42-[UIView layout]_block_invoke_2`; its
    ///   space is kept as a dot (`-[UIView.layout]`), a frame's own spaces part its image, symbol and offset;
    /// - the linker's stubs: `objc_msgSend$initWithFrame:style:`, `DYLD-STUB$$objc_release`;
    /// - what the system says when it has no name, and a bare number of at most three digits (a code).
    /// The template's part is possessive (`*+`): it holds `<` itself, and a run of them would else be tried in 2^n ways.
    private static let shape = try? NSRegularExpression(pattern: "^(?:"
        + "[A-Za-z_$][A-Za-z0-9_$]*(?:\\.(?:cold|resume|destroy|cleanup|part|isra|constprop|[0-9]{1,6})(?:\\.[0-9]{1,6})?)?"
        + "|~?[A-Za-z_][A-Za-z0-9_]*(?:::~?[A-Za-z_][A-Za-z0-9_]*|<[A-Za-z0-9_:,<>*&]*+)+"
        + "|(?:_+[0-9]*_*)?[-+]\\[[A-Za-z_][A-Za-z0-9_$.]*(?:\\([A-Za-z0-9_]*\\)?)?(?:[ .][A-Za-z_:][A-Za-z0-9_$:]*)?\\]?"
        + "(?:_block_invoke(?:_[0-9]{1,4})?)?(?:\\.[a-z]{1,10})?(?:\\.[0-9]{1,6})?"
        + "|objc_msgSend\\$[A-Za-z_][A-Za-z0-9_$:]*|DYLD-STUB\\$\\$[A-Za-z0-9_$]+"
        + "|<redacted>|<deduplicated_symbol>|<hidden>|[0-9]{1,3})$")
    /// A binary's file: `UIKitCore`, `libsystem_kernel.dylib`, `libc++.1.dylib`, `AmikaPhone.debug.dylib`.
    private static let imageShape = try? NSRegularExpression(
        pattern: "^(?:[A-Za-z_][A-Za-z0-9_+-]*(?:(?:\\.[A-Za-z0-9]{1,5}){0,3}\\.dylib)?|<hidden>)$")
    /// What has a name's letters and is none: a phone number's digits, a long hex id (a UUID with or without its
    /// dashes, a device's), a home folder's path without its slashes.
    private static let notCode = try? NSRegularExpression(
        pattern: "[0-9]{3}[-_.:,]?[0-9]{3}[-_.:,]?[0-9]{4}|[0-9A-Fa-f]{8}([-_])[0-9A-Fa-f]{4}\\1|[0-9A-Fa-f]{8}[-_][0-9A-Fa-f]{16}"
            + "|[0-9A-Fa-f]{32}|[Uu]sers(?:[a-z]|.*(?:Documents|Library|Desktop|Downloads))")
    /// The hash in a private Swift type's mangled name, always written `33_` and its 32 digits (cut short at the end).
    private static let privateHash = try? NSRegularExpression(pattern: "33_[0-9A-F]{1,32}")

    /// A name of code, whole and in one of `shape`'s forms, at most `limit` characters; else `hidden`. What this can
    /// not tell: short words already joined the way code joins them (`Marisol`, `Dad_died_today`) are a name's shape.
    public static func identifier(_ text: String, limit: Int) -> String {
        guard !text.isEmpty else { return "" }
        var name = text
        if let llvm = name.range(of: ".llvm."), name[llvm.upperBound...].allSatisfy(\.isASCIIDigitChar) { name = String(name[..<llvm.lowerBound]) }
        if name.utf8.count > limit {  // a long mangled name: its end goes, a compiler's suffix first
            guard name.utf8.count <= 4000, isName(name, shape) else { return hidden }
            if !name.contains("["), let dot = name.firstIndex(of: ".") { name = String(name[..<dot]) }
            name = String(name.prefix(limit))
            // An Objective-C block's name cut inside its `_block_invoke`: the method it is in stays.
            if name.contains("["), let end = name.lastIndex(of: "]") { name = String(name[...end]) }
            while let last = name.last, last == " " || last == "." { name.removeLast() }  // cut just before the method's name
        }
        guard isName(name, shape) else { return hidden }
        return name.replacingOccurrences(of: " ", with: ".")
    }

    static func imageName(_ text: String) -> String {
        guard !text.isEmpty else { return "unknown" }
        return text.utf8.count <= 60 && isName(text, imageShape, isImage: true) ? text : hidden
    }

    private static func isName(_ text: String, _ shape: NSRegularExpression?, isImage: Bool = false) -> Bool {
        guard let shape, let notCode, let privateHash else { return false }
        func whole(_ text: String) -> NSRange { NSRange(text.startIndex..., in: text) }
        guard text.utf8.allSatisfy({ $0 >= 32 && $0 < 127 }), shape.firstMatch(in: text, range: whole(text)) != nil else { return false }
        // Words are written apart in code (camelCase, under_scores); a sentence glued together is one long run of small
        // letters. The system's libraries do have long ones (libsystem_networkextension).
        if !(isImage && text.hasPrefix("lib")) {
            var run = 0
            for byte in text.utf8 {
                run = (97...122).contains(byte) ? run + 1 : 0
                if run > 15 { return false }
            }
        }
        let rest = privateHash.stringByReplacingMatches(in: text, range: whole(text), withTemplate: "")
        return notCode.firstMatch(in: rest, range: whole(rest)) == nil
    }

    /// From a KSCrash report (its JSON as a dictionary). nil: not a report of a crash or a kill (a clean exit, a
    /// first launch, an unexplained end: those say nothing the shield's own ledger does not).
    public init?(report: [String: Any]) {
        guard let crash = report["crash"] as? [String: Any], let error = crash["error"] as? [String: Any],
              let type = error["type"] as? String else { return nil }
        let signal = (error["signal"] as? [String: Any])?["name"] as? String
        let machInfo = error["mach"] as? [String: Any]
        let mach = machInfo?["exception_name"] as? String
        let code = machInfo?["code_name"] as? String
        var exception: String?
        if type == "nsexception" { exception = (error["nsexception"] as? [String: Any])?["name"] as? String }
        if type == "cpp_exception" { exception = (error["cpp_exception"] as? [String: Any])?["name"] as? String }
        let termination = error["termination_reason"] as? String
        let own = (report["system"] as? [String: Any])?["CFBundleExecutable"] as? String
        let frames = Self.crashedFrames(crash["threads"], own: own)
        let pattern: Pattern
        if type == "termination" {
            switch termination {
            case "memory_limit", "memory_pressure": pattern = .memory
            case "thermal": pattern = .thermal
            case "cpu": pattern = .cpu
            case "low_battery": pattern = .lowBattery
            default: return nil  // unexplained, clean, reboot, upgrade: nothing to add
            }
        } else {
            pattern = Self.pattern(type: type, signal: signal, mach: mach, frames: frames)
        }
        self.init(pattern: pattern, source: type, signal: signal, mach: mach, code: code, exception: exception,
                  termination: termination, frames: frames)
    }

    /// The pattern of a crash report, isolation first: its trap is a Swift trap too, and the frames tell them apart.
    static func pattern(type: String, signal: String?, mach: String?, frames: [String]) -> Pattern {
        let isolation = ["dispatch_assert_queue_fail", "swift_task_isCurrentExecutor", "swift_task_checkIsolated",
                         "dispatch_assert_queue"]
        if frames.contains(where: { frame in isolation.contains { frame.contains($0) } }) { return .isolationTrap }
        switch type {
        case "cpp_exception": return .cppException
        case "nsexception": return .objcException
        default: break
        }
        switch mach {
        case "EXC_BAD_ACCESS": return .badAccess
        case "EXC_BREAKPOINT", "EXC_BAD_INSTRUCTION", "EXC_ARITHMETIC": return .swiftRuntime
        default: break
        }
        switch signal {
        case "SIGSEGV", "SIGBUS": return .badAccess
        case "SIGTRAP", "SIGILL", "SIGFPE": return .swiftRuntime
        case "SIGABRT": return .abort
        default: return .other
        }
    }

    /// The crashed thread's frames: "image symbol" (or the image alone when KSCrash found no symbol).
    /// `own`: the app's executable, whose frames carry their offset too.
    static func crashedFrames(_ threads: Any?, own: String? = nil) -> [String] {
        guard let threads = threads as? [[String: Any]],
              let crashed = threads.first(where: { $0["crashed"] as? Bool == true }),
              let contents = (crashed["backtrace"] as? [String: Any])?["contents"] as? [[String: Any]] else { return [] }
        return contents.prefix(frameLimit).map { frame in
            let image = frame["object_name"] as? String
            var offset: UInt64?
            if let at = (frame["instruction_addr"] as? NSNumber)?.uint64Value,
               let base = (frame["object_addr"] as? NSNumber)?.uint64Value, base > 0, at >= base { offset = at - base }
            return Self.frame(image: image, symbol: frame["symbol_name"] as? String, offset: offset,
                              isOwn: own.map { image == $0 || image == "\($0).debug.dylib" } ?? false)
        }
    }

    /// The watchdog's kill: no report can be written (SIGKILL), so it is the shield's own evidence, a run that died
    /// with a hang as its last breadcrumb.
    public static let watchdog = NativeCrash(pattern: .watchdog, source: "breadcrumbs")

    /// What the report says about the cause: the newest real crash KSCrash recorded, else a kill it worked out, else
    /// the shield's own hang breadcrumb. nil: nothing more than "it closed".
    public static func cause(reports: [NativeCrash], ending: BadEnding?) -> NativeCrash? {
        if let crash = reports.first(where: { $0.source != "termination" }) { return crash }
        if ending?.froze == true { return watchdog }
        return reports.first
    }

    /// For the report's text.
    public var lines: [String] {
        var out = ["Cause: \(pattern.plain) (\(pattern.rawValue))"]
        let names = [mach, code, signal, exception, termination].compactMap { $0 }.filter { !$0.isEmpty }
        if !names.isEmpty { out.append("Native: " + names.joined(separator: ", ")) }
        if !frames.isEmpty {
            out.append("Stack (crashed thread, innermost first):")
            out += frames.enumerated().map { "\($0.offset) \($0.element)" }
        }
        return out
    }
}
