"""lint_crash.py: crash classes in shipping Swift (docs/briefs/crash-proof.md, step 3)."""
import subprocess
from pathlib import Path

import lint_crash as lint

ROOT = Path(__file__).resolve().parents[2]


def names(text):
    return [name for _, name, _ in lint.problems(text)]


# Soul.cardLine before crash-proof: `range(of:)` is nil for a pronoun with a joined mark ("they" + a skin tone).
OLD_SOUL = """
            while let m = re.search(rest) {
                let found = m.group(1) ?? ""
                let range = rest.range(of: m.group(0) ?? "")!
"""


def test_the_old_card_line_is_found():
    assert names(OLD_SOUL) == ["force unwrap of outside input"]


def test_the_fixed_card_line_passes():
    assert names(OLD_SOUL.replace('?? "")!', '?? "") ?? (m.start..<m.end)')) == []


def test_the_old_file_has_the_line_and_the_fixed_one_does_not():
    old = subprocess.run(["git", "show", "a33feda:AmikaCore/Sources/AmikaCore/Soul.swift"], cwd=ROOT,
                         capture_output=True, text=True)
    if old.returncode != 0:  # a shallow clone without that commit: the text case above still holds the shape
        return
    new = (ROOT / "AmikaCore/Sources/AmikaCore/Soul.swift").read_text()
    assert any("rest.range(of:" in line for _, _, line in lint.problems(old.stdout))
    assert not any("rest.range(of:" in line for _, _, line in lint.problems(new))


def test_each_class():
    assert names("let x = try! load()") == ["try!"]
    assert names("let v = view as! UILabel") == ["as!"]
    assert names('fatalError("no")') == ["trap"]
    assert names("precondition(n > 0)") == ["trap"]
    assert names("let n = Int(text)!") == ["force unwrap of outside input"]
    assert names("let d = try Data(contentsOf: url); let u = URL(string: link)!") == ["force unwrap of outside input"]
    assert names("let s = UserDefaults.standard.string(forKey: k)!") == ["force unwrap of outside input"]
    assert names("let a = list.first!") == ["force unwrap of a collection end"]
    assert names("let b = values.max()!") == ["force unwrap of a collection end"]
    assert names("DispatchQueue.main.sync { }") == ["blocking wait"]
    assert names("semaphore.wait()") == ["blocking wait"]
    assert names("Thread.sleep(forTimeInterval: 1)") == ["blocking wait"]
    assert names("usleep(100)") == ["blocking wait"]


def test_safe_shapes_pass():
    assert names('static let site = URL(string: "https://example.com")!') == []  # a constant URL
    assert names("_ = semaphore.wait(timeout: .now() + 5)") == []
    assert names("if a != b { }") == []
    assert names("let n = Int(text) ?? 0") == []
    assert names('let s = "Stop! Int(x)! try! as!"') == []  # inside a string
    assert names("// try! as! fatalError(") == []  # a comment
    assert names('let u = URL(string: "\\(scheme)://x")!') == ["force unwrap of outside input"]  # built at run time


def test_multiline_strings_are_skipped():
    text = 'let doc = """\nlet x = try! y\n"""\nlet z = 1'
    assert names(text) == []


def test_the_shipping_tree_passes_and_every_allowed_entry_is_used(capsys):
    assert lint.main([]) == 0, capsys.readouterr().out
    assert all(reason.strip() for _, _, reason in lint.ALLOWED)


def test_tests_are_not_linted(tmp_path):
    folder = tmp_path / "AmikaCoreTests"
    folder.mkdir()
    (folder / "X.swift").write_text("let x = try! y")
    assert lint.main([str(tmp_path)]) == 0


def test_the_gate_runs_it():
    assert "lint_crash.py" in (ROOT / ".github/scripts/check_all.sh").read_text()
