// IsolationProbe <case>: runs one callback shape and exits 0 when the callback ran. A shape that Swift 6's
// dynamic isolation check rejects ends the process with a trap (SIGILL/SIGTRAP), which the tests assert.
import Dispatch
import Foundation
import FrameworkStandIn

let shapes = Shapes()
let nonisolatedCapture = NonisolatedCapture()
let delegateOld = DelegateOld()
let delegateNew = DelegateNew()

let cases: [String: @MainActor () -> Void] = [
    "tap-old": { shapes.tapOld() },
    "tap-new": { shapes.tapNew() },
    "reply-old": { shapes.replyOld() },
    "reply-new": { shapes.replyNew() },
    "error-old": { shapes.errorOld() },
    "error-new": { shapes.errorNew() },
    "error-old-captures-nothing": { shapes.errorOldCapturesNothing() },
    "error-new-captures-nothing": { shapes.errorNewCapturesNothing() },
    "forwarded-sendable-parameter": { shapes.forwardedSendableParameter() },
    "forwarded-plain-parameter": { shapes.forwardedPlainParameter() },
    "sdk-sendable-parameter": { shapes.sdkSendableParameter() },
    "handler-property-old": { shapes.handlerPropertyOld() },
    "handler-property-new": { shapes.handlerPropertyNew() },
    "observer-old": { shapes.observerOld() },
    "observer-new": { shapes.observerNew() },
    "continuation-old": { Task { await shapes.continuationOld() } },
    "continuation-new": { Task { await shapes.continuationNew() } },
    "helper-new": { shapes.helperNew() },
    "synchronous-block-on-main": { shapes.synchronousBlockOnMain() },
    "main-queue-callback": { shapes.mainQueueCallback() },
    "main-queue-assume-isolated": { shapes.mainQueueAssumeIsolated() },
    "dispatch-queue-async": { shapes.dispatchQueueAsync() },
    "nested-in-main-actor-task-old": { shapes.nestedInMainActorTaskOld(Session()) },
    "nonisolated-class": { nonisolatedCapture.start() },
    "delegate-old": { delegateOld.start() },
    "delegate-new": { delegateNew.start() },
]

let name = CommandLine.arguments.dropFirst().first ?? ""
if name == "--list" {
    print(cases.keys.sorted().joined(separator: "\n"))
    exit(0)
}
guard let run = cases[name] else {
    FileHandle.standardError.write(Data("unknown case '\(name)'; --list prints them\n".utf8))
    exit(2)
}
run()
// A callback that never arrives is a failure of its own, not a pass and not a trap.
DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
    print("TIMEOUT \(name)")
    exit(3)
}
dispatchMain()
