"""lint_unwrapped_self.py: `self?.` after `guard let self` in the same block (a compile error on Xcode 26.3)."""
import lint_unwrapped_self as lint

# The shape that reached the macOS run on 2026-12-02 (AmikaWatch/Services/WatchResilience.swift).
OLD = """
        connectivity.onResilience = { [weak self] wire in
            switch wire {
            case .phoneLink(let report):
                guard let self, report.supersedes(self.phone) else { return }
                self.phone = report
                self?.linkChanged()
            case .digestCurrent(let current):
                self?.model?.digestConfirmed(digestId: current.digestId)
            case .crashReport:
                break
            }
        }
"""


def test_the_shape_that_broke_the_build_is_found_once():
    found = lint.problems(OLD)
    assert [line for _, line in found] == ["self?.linkChanged()"]
    assert found[0][0] == 7  # its line number in the text


def test_the_next_case_may_still_chain_on_the_optional():
    assert lint.problems(OLD.replace("self?.linkChanged()", "self.linkChanged()")) == []


def test_a_guard_unwraps_to_the_end_of_its_closure_and_no_further():
    text = """
    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self?.tick()
            }
        }
        other = { [weak self] in
            self?.tick()
        }
    }
"""
    assert [line for _, line in lint.problems(text)] == ["self?.tick()"]


def test_if_let_self_and_comments_are_left_alone():
    text = """
        handler = { [weak self] in
            if let self { self.go() }
            self?.stop()
            guard let self else { return }
            // self?.old() was here
            self.go()
        }
"""
    assert lint.problems(text) == []


def test_the_app_code_is_clean(capsys):
    assert lint.main([]) == 0
    assert "none in" in capsys.readouterr().out
