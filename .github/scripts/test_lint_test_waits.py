"""lint_test_waits.py: a test's wait for an event polls and is bounded at 600 s (F-ci-113)."""
import lint_test_waits as lint


def bounds(text):
    return [bound for _, _, bound in lint.problems(text)]


def test_a_short_where_poll_is_found_with_its_bound():
    text = "        for _ in 0..<200 where transport.sent.isEmpty { try await Task.sleep(nanoseconds: 5_000_000) }\n"
    assert bounds(text) == [1.0]


def test_a_poll_bounded_at_600_s_passes_in_every_sleep_unit():
    for loop in ("for _ in 0..<60_000 where x == nil { try await Task.sleep(for: .milliseconds(10)) }",
                 "for _ in 0..<600 where x == nil { try await Task.sleep(for: .seconds(1)) }",
                 "for _ in 0..<60_000 where x == nil { try await Task.sleep(nanoseconds: 10_000_000) }",
                 "for _ in 0..<60_000 where x == nil { Thread.sleep(forTimeInterval: 0.01) }",
                 "for _ in 0..<600_000 where x == nil { usleep(1_000) }"):
        assert bounds(loop) == [], loop


def test_a_loop_that_sleeps_and_breaks_is_a_poll_and_one_that_only_paces_is_not():
    poll = """
        for _ in 0..<100 {
            if done { break }
            Thread.sleep(forTimeInterval: 0.01)
        }
"""
    assert bounds(poll) == [1.0]
    assert bounds(poll.replace("if done { break }", "tick()")) == []  # paces a fake clock: not a wait


def test_a_loop_that_never_sleeps_is_not_read():
    assert bounds("for _ in 0..<3 where !done { flow.handle(.next) }") == []


def test_a_short_deadline_in_a_while_is_found():
    text = "while store.pending && Date().timeIntervalSince(waited) < 60 { Thread.sleep(forTimeInterval: 0.01) }"
    assert bounds(text) == [60.0]
    assert bounds(text.replace("< 60", "< 600")) == []


def test_a_short_semaphore_wait_is_found_and_one_expecting_a_timeout_is_not():
    assert bounds("#expect(done.wait(timeout: .now() + 5) == .success)") == [5.0]
    assert bounds("#expect(done.wait(timeout: .now() + 600) == .success)") == []
    assert bounds("#expect(done.wait(timeout: .now() + 0.2) == .timedOut)  // it must not end yet") == []


def test_a_deliberate_short_bound_is_marked_on_its_line_or_the_one_above():
    text = """
        // wait-lint: timing. A stopped ticket must leave at once.
        #expect(done.wait(timeout: .now() + 0.2) == .success)
        #expect(other.wait(timeout: .now() + 0.3) == .success)  // wait-lint: timing. Cut within a token.
"""
    assert bounds(text) == []


def test_the_line_numbers_are_the_files():
    found = lint.problems("\n\n#expect(done.wait(timeout: .now() + 5) == .success)")
    assert found[0][0] == 3


def test_core_tests_have_no_short_wait_today():
    assert lint.main([]) == 0


def test_a_global_queue_in_test_code_is_found_and_one_in_a_string_or_a_comment_is_not():
    used = "        DispatchQueue.global().async { screen.load(); done.signal() }\n"
    assert [n for n, _ in lint.global_queues("let a = 1\n" + used)] == [2]
    assert lint.global_queues("        DispatchQueue.global(qos: .utility).async { work() }") != []
    quoted = '        #expect(source.contains("DispatchQueue.global(qos: .utility).async { store.retry() }"))'
    assert lint.global_queues(quoted) == []
    assert lint.global_queues("        // DispatchQueue.global().async would wait for a pool thread") == []
    assert lint.global_queues('        let s = "a \\" quote"; DispatchQueue.global().async { }') != []


def test_a_deliberate_global_queue_is_marked_on_its_line_or_the_one_above():
    marked = "        // wait-lint: queue, the test is about the queue itself\n        DispatchQueue.global().async { f() }"
    assert lint.global_queues(marked) == []
    assert lint.global_queues("        DispatchQueue.global().async { f() }  // wait-lint: queue, as above") == []


def test_core_tests_put_nothing_on_a_global_queue_today():
    for file in sorted((lint.ROOT / "AmikaCore" / "Tests").rglob("*.swift")):
        assert lint.global_queues(file.read_text(encoding="utf-8")) == [], file.name
