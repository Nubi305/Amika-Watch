"""lint_isolation: a framework callback literal written in @MainActor code must be @Sendable (docs/ISOLATION.md)."""
from pathlib import Path

import lint_isolation

ROOT = Path(__file__).resolve().parents[2]


def problems(source: str, known: frozenset = frozenset()) -> list[str]:
    return lint_isolation.lint_source("X.swift", source, set(known))


def lines(source: str, known: frozenset = frozenset()) -> list[int]:
    return [int(p.split(":")[1]) for p in problems(source, known)]


OLD = """
@MainActor
final class Player {
    func tap() {
        input.installTap(onBus: 0, bufferSize: 1_024, format: format) { [weak self] buffer, _ in
            Task { @MainActor in self?.consume(buffer.frameLength) }
        }
    }
    func ping() {
        session.sendMessage(wire, replyHandler: { [weak self] reply in
            Task { @MainActor in self?.got(reply.count) }
        }, errorHandler: { _ in })
        session.sendMessage(wire, replyHandler: nil) { _ in }
    }
}
"""


def test_the_old_shape_is_reported_at_each_literal():
    assert lines(OLD) == [5, 10, 12, 13]
    assert "installTap" in problems(OLD)[0] and "docs/ISOLATION.md" in problems(OLD)[0]


def test_sendable_literals_pass():
    new = OLD.replace("{ [weak self]", "{ @Sendable [weak self]").replace("{ _ in", "{ @Sendable _ in")
    assert problems(new) == []


def test_a_reviewed_comment_with_a_reason_passes_and_a_bare_one_does_not():
    source = """
@MainActor final class A {
    func a() {
        // isolation: delivered on the main queue, documented for this API
        center.addObserver(forName: name, object: nil, queue: .main) { _ in self.replan() }
        center.addObserver(forName: name, object: nil, queue: nil) { _ in }  // isolation: ok
    }
}
"""
    assert lines(source) == [6]


def test_code_that_is_not_main_actor_is_left_alone():
    source = """
final class MicRecorder: @unchecked Sendable {
    func start() {
        input.installTap(onBus: 0, bufferSize: 1_024, format: format) { [weak self] buffer, _ in self?.consume(buffer) }
    }
}
actor Store {
    func go() { session.sendMessage(wire, replyHandler: nil) { _ in } }
}
@MainActor final class Engine {
    nonisolated func observe() {
        store.execute(HKObserverQuery(sampleType: heart, predicate: nil) { _, completion, _ in completion() })
    }
    struct Nested {  // a nested type does not inherit the actor
        func go() { session.sendMessage(wire, replyHandler: nil) { _ in } }
    }
    func detached() {
        Task.detached { session.sendMessage(wire, replyHandler: nil) { _ in } }
    }
}
"""
    assert problems(source) == []


def test_main_actor_by_function_view_extension_and_closure():
    source = """
enum Notifier {
    @MainActor
    static func ask() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
    }
    static func free() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
    }
}
struct Row: View {
    var body: some View {
        Button("Go") { session.sendMessage(wire, replyHandler: nil) { _ in } }
    }
}
extension Model {
    func more() { node.scheduleBuffer(buffer) { self.done() } }
}
final class Relay: @unchecked Sendable {
    func hop() {
        Task { @MainActor in
            session.sendMessage(wire, replyHandler: nil) { _ in }
        }
    }
}
"""
    assert lines(source, frozenset({"Model"})) == [5, 13, 17, 22]


def test_trailing_closure_without_parentheses_and_handler_properties():
    source = """
@MainActor final class A {
    func a() async {
        let ok = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
        }
        browser.stateUpdateHandler = { [weak self] state in self?.changed(state) }
        monitor.pathUpdateHandler = { @Sendable path in print(path) }
    }
}
"""
    assert lines(source) == [5, 7]


def test_notification_add_is_checked_and_other_adds_are_not():
    source = """
@MainActor final class A {
    func a() {
        UNUserNotificationCenter.current().add(request) { _ in }
        items.add(thing) { _ in }
    }
}
"""
    assert lines(source) == [4]


def test_a_condition_body_and_non_closure_braces_are_not_closures():
    source = """
@MainActor final class A {
    func unlock() async throws {
        if try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock") {
            locked = false
        }
        session.sendMessage(items.map { $0.name }.joined(), replyHandler: nil, errorHandler: handler)
        let granted = try await center.requestAuthorization(options: [.alert])
    }
    func requestAuthorization(_ done: @escaping () -> Void) {
        done()
    }
}
"""
    assert problems(source) == []


def test_comments_and_strings_are_not_code():
    source = '''
@MainActor final class A {
    // session.sendMessage(wire, replyHandler: nil) { _ in }
    /* input.installTap(onBus: 0) { _, _ in } */
    let text = "installTap(onBus: 0) { _, _ in } \\(names.map { "\\($0)" }) }"
    let more = """
        session.sendMessage(wire, replyHandler: nil) { _ in }
        """
    func real() { session.sendMessage(wire, replyHandler: nil) { _ in } }
}
'''
    assert lines(source) == [9]


def test_preconcurrency_conformance_is_reported():
    source = """
@MainActor
final class Manager: NSObject, @preconcurrency WCSessionDelegate {
}
// isolation: every method of this protocol is documented to arrive on the main queue
extension Other: @preconcurrency SomeMainQueueDelegate {
}
"""
    found = problems(source)
    assert len(found) == 1 and ":3:" in found[0] and "@preconcurrency" in found[0]


def test_main_actor_types_are_collected_for_extensions():
    known = lint_isolation.main_actor_types({"a.swift": lint_isolation.strip(
        "@MainActor\n@Observable\nfinal class Model {}\nstruct Row: View {}\nfinal class Free {}\nenum Keys {}\n")})
    assert known == {"Model", "Row"}


def test_the_repository_passes():
    assert lint_isolation.lint(ROOT) == []


def test_the_guard_still_reads_the_files_it_was_written_for():
    """If these move or the scan stops seeing them, the pass above means nothing."""
    watch = (ROOT / "AmikaWatch/Services/WatchConnectivityManager.swift").read_text(encoding="utf-8")
    assert "replyHandler: { @Sendable [weak self] reply in" in watch
    old = watch.replace("{ @Sendable ", "{ ")
    found = lint_isolation.lint_source("W.swift", old, {"WatchConnectivityManager"})
    assert len(found) == 3 and all("sendMessage" in p for p in found)
