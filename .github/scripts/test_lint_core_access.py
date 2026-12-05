"""lint_core_access.py: app code may use only public AmikaCore names (Xcode 26.3 refuses the rest; Linux never sees it)."""
import lint_core_access as lint


def write(tmp, rel, text):
    path = tmp / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def run(tmp, monkeypatch, core, app):
    write(tmp, "AmikaCore/Sources/AmikaCore/Core.swift", core)
    write(tmp, "AmikaPhone/App.swift", app)
    monkeypatch.setattr(lint, "ROOT", tmp)
    monkeypatch.setattr(lint, "CORE", tmp / "AmikaCore" / "Sources" / "AmikaCore")
    return lint.problems()


CORE = """public enum Honesty {
    static let rolePlayTurns = 6
    public static let honestLine = "Yes"
    public static func said(_ s: String) -> String { s }
}

enum Hidden {
    static let x = 1
}

public extension Honesty {
    static let fromPublicExtension = 2
}

public enum Mode: String {
    case full, lite
}
"""


def test_the_shape_that_broke_the_build_is_found(tmp_path, monkeypatch):
    found = run(tmp_path, monkeypatch, CORE, "let n = Honesty.rolePlayTurns\n")
    assert found == ["AmikaPhone/App.swift:1: Honesty.rolePlayTurns is not public in AmikaCore"]


def test_public_members_public_extensions_and_enum_cases_pass(tmp_path, monkeypatch):
    app = ('let a = Honesty.honestLine\nlet b = Honesty.said("x")\nlet c = Honesty.fromPublicExtension\n'
           'let d = Mode.full\n// Honesty.rolePlayTurns in a comment\nlet e = "Honesty.rolePlayTurns in a string"\n')
    assert run(tmp_path, monkeypatch, CORE, app) == []


def test_an_internal_core_type_used_by_the_app_is_found(tmp_path, monkeypatch):
    found = run(tmp_path, monkeypatch, CORE, "let h = Hidden.x\n")
    assert found == ["AmikaPhone/App.swift:1: AmikaCore's Hidden is not public"]


def test_an_app_type_with_the_same_name_is_the_apps_own(tmp_path, monkeypatch):
    assert run(tmp_path, monkeypatch, CORE, "enum Hidden { static let x = 2 }\nlet h = Hidden.x\n") == []


INITS = """public struct Start: Sendable {
    public var plan: Int
}

public struct Made {
    public var a: Int
    public init(a: Int) { self.a = a }
}

public struct Later {
    public var a: Int
}

public extension Later {
    init(b: Int) { self.a = b }
}

public final class Box {
    public init() {}
}

public enum Raw: Int {
    case one = 1
}
"""


def test_a_public_struct_built_through_its_implicit_initializer_is_found(tmp_path, monkeypatch):
    # CI run 47510274805: "'PocketTurnStart' initializer is inaccessible due to 'internal' protection level".
    found = run(tmp_path, monkeypatch, INITS, "let s = Start(plan: 1).plan\n")
    assert found == ["AmikaPhone/App.swift:1: AmikaCore's Start has no public init (its implicit one is internal)"]


def test_public_inits_in_the_type_or_a_public_extension_pass_and_so_do_enums(tmp_path, monkeypatch):
    app = ("let m = Made(a: 1)\nlet l = Later(b: 2)\nlet b = Box()\nlet r = Raw(rawValue: 1)\n"
           "let t: Start? = nil\nlet x = Foo.Start(plan: 1)\n")
    assert run(tmp_path, monkeypatch, INITS, app) == []


def test_the_lead_is_clean(capsys):
    assert lint.main() == 0
