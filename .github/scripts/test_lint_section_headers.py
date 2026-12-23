"""lint_section_headers.py: every iPhone section header draws palette text (ci-green, the Settings first-row contrast)."""
import lint_section_headers as lint


def write(tmp_path, body):
    (tmp_path / "V.swift").write_text(body, encoding="utf-8")
    return lint.main(tmp_path)


def test_the_app_passes():
    assert lint.main() == 0


def test_a_titled_section_draws_the_system_grey(tmp_path):
    assert write(tmp_path, 'List { Section("Voice") { Text("x") } }') == 1
    assert write(tmp_path, "List { Section(row.name) { Text(row.detail) } }") == 1


def test_section_amika_passes(tmp_path):
    assert write(tmp_path, 'List { Section(amika: "Voice") { Text("x") } }') == 0


def test_a_header_closure_needs_a_palette_colour(tmp_path):
    assert write(tmp_path, 'Section { Text("x") } header: {\n    Text("Watch Talk")\n}') == 1
    assert write(tmp_path, 'Section { Text("x") } header: {\n    Text("Watch Talk").foregroundStyle(.amikaText)\n}') == 0
    assert write(tmp_path, 'Section { Text("x") } header: { if let k { Text(k.heading).foregroundStyle(.amikaText) } }') == 0
