"""lint_apostrophes.py: no memory rule reads his words around the apostrophe straightening (lead, round 15)."""
import lint_apostrophes as lint

HEAD = "import re\nclass _Rule:\n    def __init__(self, p):\n        self._p = re.compile(p)\n"


def py(tmp_path, body):
    f = tmp_path / "memory.py"
    f.write_text(HEAD + body)
    return lint.python_findings(f)


def swift(tmp_path, body):
    f = tmp_path / "MemoryRules.swift"
    f.write_text(body)
    return lint.swift_findings(f)


def test_the_repository_passes():
    assert lint.main(["lint"]) == 0


def test_a_compile_outside_the_rule_class_is_found(tmp_path):
    assert len(py(tmp_path, "_CANCEL = re.compile(r\"can't\")\n")) == 1
    assert py(tmp_path, "_CANCEL = _Rule(r\"can't\")\n") == []


def test_a_direct_read_with_an_apostrophe_needs_straight_text(tmp_path):
    assert len(py(tmp_path, "def f(t):\n    return re.search(r\"don'?t\", t)\n")) == 1
    assert py(tmp_path, "def f(t):\n    return re.search(r\"don'?t\", straight(t))\n") == []
    assert py(tmp_path, "def f(t):\n    return re.search(r\"\\bdont\\b\", t)\n") == []
    assert len(py(tmp_path, "def f(w):\n    return re.sub(r\"'s$\", \"\", w)\n")) == 1


def test_a_comparison_with_an_apostrophe_needs_straight_text(tmp_path):
    assert len(py(tmp_path, "def f(r):\n    return \"'\" in r\n")) == 1
    assert py(tmp_path, "def f(r):\n    return \"'\" in straight(r)\n") == []
    assert py(tmp_path, "def f(s):\n    return s[0] == \"'\"  # straightened above\n") == []


def test_swift_reads_outside_pyregex_are_found(tmp_path):
    assert len(swift(tmp_path, "let r = try NSRegularExpression(pattern: p)\n")) == 1
    assert swift(tmp_path, "final class PyRegex {\n    init() { r = try NSRegularExpression(pattern: p) }\n}\n") == []
    assert len(swift(tmp_path, "if w.pyEndsWith(\"'s\") { }\n")) == 1
    assert swift(tmp_path, "if straight(w).pyEndsWith(\"'s\") { }\n") == []
    assert swift(tmp_path, "if u == \"'\" { }  // straightened above\n") == []


def test_one_mark_handled_on_its_own_is_found(tmp_path):
    f = tmp_path / "about_him.py"
    f.write_text('"""Doc with ’ is fine."""\n_MARKS = str.maketrans({c: "\'" for c in "\\u2019"})\nX = "’s"\n')
    assert [x.split(":")[1] for x in lint.python_marks(f)] == ["3"]
    s = tmp_path / "Learn.swift"
    s.write_text('static let marks: Set<Unicode.Scalar> = ["\\u{2019}",\n    "\\u{2018}"]\n/// ’ in a comment\nlet t = PyRe("[a-z\\u{2019}]")\n')
    assert [x.split(":")[1] for x in lint.swift_marks(s)] == ["4"]


def test_the_learn_call_entry_straightens_both(tmp_path):
    f = tmp_path / "about_him.py"
    f.write_text("def about_him(fact, said):\n    return _filed(fact, said)\n")
    assert len(lint.entry_findings(f, "about_him", False)) == 1
    f.write_text("def about_him(fact, said):\n    f, s = straight(fact), straight(said)\n    return _filed(f, s)\n")
    assert lint.entry_findings(f, "about_him", False) == []


def test_brain_cares_known_replaces_pass_and_a_new_one_fails(tmp_path):
    known = 'let t = text.replacingOccurrences(of: "’", with: "\'", options: .literal)'
    f = tmp_path / "BrainCare.swift"
    f.write_text(f"    {known}\n    {known}\n")
    assert lint.swift_marks(f) == []
    f.write_text(f"    {known}\n    {known}\n    {known}\n")  # one more than it holds today
    assert len(lint.swift_marks(f)) == 1
    f.write_text('    let w = word.replacingOccurrences(of: "‘", with: "\'")\n')
    assert len(lint.swift_marks(f)) == 1
