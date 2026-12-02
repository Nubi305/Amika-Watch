// Runs each IsolationProbe case in its own process and asserts which shapes trap (docs/ISOLATION.md).
// Measured with Swift 6.2.4 on Linux; the macOS CI's toolchain is the judge there (not run on macOS from here).
import Foundation
import Testing

enum Outcome: Equatable, CustomStringConvertible {
    case ran                 // exit 0: the callback ran
    case trapped(Int32)      // ended by a signal
    case other(Int32)        // any other exit code (3 = the callback never came)

    var description: String {
        switch self {
        case .ran: "ran"
        case .trapped(let signal): "trapped (signal \(signal))"
        case .other(let code): "exit \(code)"
        }
    }
    var isTrap: Bool { if case .trapped = self { true } else { false } }
}

/// The probe sits beside the test bundle: `.build/<config>/IsolationProbe`.
private func probeURL() -> URL {
    #if os(macOS)
    for bundle in Bundle.allBundles where bundle.bundlePath.hasSuffix(".xctest") {
        return bundle.bundleURL.deletingLastPathComponent().appendingPathComponent("IsolationProbe")
    }
    #endif
    return URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("IsolationProbe")
}

private func run(_ name: String) throws -> (outcome: Outcome, output: String) {
    let process = Process()
    process.executableURL = probeURL()
    process.arguments = [name]
    var environment = ProcessInfo.processInfo.environment
    environment["SWIFT_BACKTRACE"] = "enable=no"  // a trap is expected: no backtrace, no wait for one
    process.environment = environment
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    let output = String(decoding: data, as: UTF8.self)
    if process.terminationReason == .uncaughtSignal { return (.trapped(process.terminationStatus), output) }
    return (process.terminationStatus == 0 ? .ran : .other(process.terminationStatus), output)
}

/// A closure literal written in @MainActor code and handed straight to a module without strict concurrency
/// (every Apple framework whose parameter is not `@Sendable`) is checked at entry: called off-main, it traps.
let trapping = [
    "tap-old", "reply-old", "error-old", "error-old-captures-nothing", "observer-old", "continuation-old",
    "nested-in-main-actor-task-old", "delegate-old",
]

/// The fix (`@Sendable` on the literal, or the literal in a nonisolated helper, or a nonisolated delegate method).
let fixed = [
    "tap-new", "reply-new", "error-new", "error-new-captures-nothing", "observer-new", "continuation-new",
    "helper-new", "delegate-new",
]

/// Shapes that never needed a fix, kept so the audit's "safe" verdicts are measured, not argued:
/// a parameter that is already `@Sendable` (the SDK's or our own wrapper's), a nonisolated class, a synchronous
/// block, a main-queue callback. Two did not trap here although the literal is @MainActor: a handler assigned to
/// a property, and a literal forwarded through a Swift 6 wrapper's plain parameter. Both run main-actor code on a
/// background thread without any check, so they are fixed in the apps all the same.
let safeAsWritten = [
    "sdk-sendable-parameter", "forwarded-sendable-parameter", "nonisolated-class", "synchronous-block-on-main",
    "main-queue-callback", "main-queue-assume-isolated", "handler-property-new", "dispatch-queue-async",
    "handler-property-old", "forwarded-plain-parameter",
]

@Suite struct IsolationShapes {
    @Test(arguments: trapping) func oldShapeTraps(_ name: String) throws {
        let result = try run(name)
        #expect(result.outcome.isTrap, "\(name): \(result.outcome), expected a trap")
        #expect(!result.output.contains("DONE"), "\(name) ran its callback before the trap")
    }

    @Test(arguments: fixed) func newShapeRuns(_ name: String) throws {
        let result = try run(name)
        #expect(result.outcome == .ran, "\(name): \(result.outcome)")
        #expect(result.output.contains("DONE"))
    }

    @Test(arguments: safeAsWritten) func safeShapeRuns(_ name: String) throws {
        let result = try run(name)
        #expect(result.outcome == .ran, "\(name): \(result.outcome)")
    }

    /// Every case the probe has is asserted by one of the lists: a new shape cannot be added without a verdict.
    @Test func everyCaseHasAVerdict() throws {
        let listed = try run("--list").output.split(separator: "\n").map(String.init).sorted()
        #expect(listed == (trapping + fixed + safeAsWritten).sorted())
        #expect(try run("no-such-case").outcome == .other(2))
    }
}
