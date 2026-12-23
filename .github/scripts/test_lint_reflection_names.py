"""lint_reflection_names.py: no name built by reflection in AmikaCore's sources (ci-green, Compiles 50966845757 and
50956552280: MotionBone.vrmName's String(describing: self) per frame held the macOS test pool)."""
import lint_reflection_names as lint


def write(tmp_path, body):
    path = tmp_path / "A.swift"
    path.write_text(body, encoding="utf-8")
    return lint.main([str(path)])


def test_amikacore_passes():
    assert lint.main([]) == 0


def test_each_reflection_shape_fails(tmp_path):
    assert write(tmp_path, "enum B { case a\n    var name: String { String(describing: self) }\n}\n") == 1
    assert write(tmp_path, 'enum B { case a\n    var name: String { "\\(self)" }\n}\n') == 1
    assert write(tmp_path, 'enum B { case a\n    var name: String { "bone \\( self ) here" }\n}\n') == 1
    assert write(tmp_path, "let m = Mirror(reflecting: value)\n") == 1


def test_a_table_built_once_and_other_interpolation_pass(tmp_path):
    body = ('enum B: Int, CaseIterable { case a, b\n'
            '    private static let names = ["a", "b"]\n'
            '    var name: String { B.names[rawValue] }\n'
            '    var label: String { "bone \\(name)" }\n'
            '    func describe(_ x: Int) -> String { String(describing: x) }\n}\n')
    assert write(tmp_path, body) == 0


def test_a_comment_is_not_read_and_a_marked_one_off_passes(tmp_path):
    assert write(tmp_path, "// was String(describing: self), per frame\nlet x = 1\n") == 0
    body = ("// reflection-lint: once: the error's message, built when it is thrown\n"
            'let message = "unknown bone \\(self)"\n')
    assert write(tmp_path, body) == 0
    assert write(tmp_path, 'let message = "unknown bone \\(self)"  // reflection-lint: once: an error message\n') == 0
