"""lint_test_clock.py: a test that calls an AmikaCore function whose clock defaults to now passes its own clock, or
says on the line why the real clock is fine (lead, 2026-12-12)."""
import lint_test_clock as lint

DECLS = lint.clocked_functions()


def names():
    return {f"{d.owner}.{d.name}({d.clock}:)" for d in DECLS}


def test_the_list_keeps_itself_from_the_sources():
    assert {"PhoneTurnOutbox.append(now:)", "PhoneTurnOutbox.prune(now:)", "PhoneTurnOutbox.restore(now:)",
            "ArtPackStore.discardStaging(now:)", "DeedBooked.init(now:)", "BridgeClient.exportData(now:)",
            "ReplyLedger.init(at:)", "ReplyLedger.stamp(at:)"} <= names()


def flagged(tmp_path, body):
    test = tmp_path / "SomeTests.swift"
    test.write_text(body)
    return [(line, d.name) for _, line, _, d in lint.flagged([test], DECLS)]


def test_a_call_without_its_clock_is_found(tmp_path):
    body = "func f() {\n    var outbox = PhoneTurnOutbox()\n    outbox.append(turn)\n    outbox.prune()\n}\n"
    assert flagged(tmp_path, body) == [(3, "append"), (4, "prune")]


def test_a_call_with_its_clock_or_a_reason_passes(tmp_path):
    body = ("func f() {\n    var outbox = PhoneTurnOutbox()\n    outbox.append(turn, now: day)\n"
            "    outbox.prune()  // clock-lint: nothing in it is dated\n    // clock-lint: an empty outbox\n"
            "    outbox.prune()\n}\n")
    assert flagged(tmp_path, body) == []


def test_another_types_method_of_the_same_name_is_not_read(tmp_path):
    body = "func f() {\n    var calls: [String] = []\n    calls.append(text)\n    let d = message.dictionary()\n}\n"
    assert flagged(tmp_path, body) == []


def test_another_overload_or_init_is_not_read(tmp_path):
    body = "func f() {\n    store.discardStaging()\n    var ledger = ReplyLedger()\n}\n"
    assert flagged(tmp_path, body) == []
    assert flagged(tmp_path, "func f() {\n    _ = ReplyLedger(restoring: kept)\n}\n") == [(2, "init")]


def test_the_tree_passes_with_every_allow_entry_matching():
    assert lint.main([]) == 0  # check_all's step: no new call, no stale ALLOW entry


def test_a_new_call_fails_the_gate(tmp_path):
    test = tmp_path / "NewTests.swift"
    test.write_text("func f() {\n    var outbox = PhoneTurnOutbox()\n    outbox.prune()\n}\n")
    assert lint.main([str(test)]) == 1
    assert lint.main(["--report", str(test)]) == 0
