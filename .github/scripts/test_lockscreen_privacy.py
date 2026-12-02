"""Spec 20.1 T4: sender names on a widget, complication or Smart Stack card are hidden on a locked device.

A static guard: every SwiftUI Text built from `names` in a lock-screen surface must carry `.privacySensitive()` on the
same statement. Whether WidgetKit really redacts it on a locked Watch or iPhone is not measured here (device-only)."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SURFACES = ["AmikaComplication", "AmikaWidgets"]


def unguarded(source: str) -> list[str]:
    lines = source.splitlines()
    bad = []
    for i, line in enumerate(lines):
        if re.search(r"Text\([^)]*\bnames\b", line):
            statement = line + "".join(lines[i + 1:i + 3])  # modifiers continue on the next lines
            if ".privacySensitive()" not in statement:
                bad.append(line.strip())
    return bad


def test_guard_catches_a_bare_names_text():
    assert unguarded('Text(snap.names.joined(separator: ", ")).font(.caption)\n Spacer()') != []
    assert unguarded('Text(snap.names.joined(separator: ", "))\n    .privacySensitive()') == []


def test_every_lock_screen_names_text_is_privacy_sensitive():
    found = {}
    for folder in SURFACES:
        for swift in (ROOT / folder).rglob("*.swift"):
            bad = unguarded(swift.read_text())
            if bad:
                found[str(swift.relative_to(ROOT))] = bad
    assert found == {}
