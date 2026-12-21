"""store-ready step 4 (HIG 12): a button is destructive only when it deletes something. Stop Companion Mode ends a
session that Start begins again, so it is a plain button (Apple's HIG, Buttons: 'destructive' is for data loss)."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VOICE = ROOT / "AmikaWatch/Views/VoiceViews.swift"


def stop_button(text: str) -> str:
    m = re.search(r'Button\("Stop Companion Mode"[^)]*\)', text)
    assert m, "no Stop Companion Mode button in VoiceViews.swift: update this test"
    return m.group(0)


def test_stop_companion_mode_is_a_plain_button():
    assert "role:" not in stop_button(VOICE.read_text(encoding="utf-8"))


def test_the_check_bites_on_a_destructive_role():
    text = VOICE.read_text(encoding="utf-8").replace('Button("Stop Companion Mode")',
                                                     'Button("Stop Companion Mode", role: .destructive)')
    assert "role: .destructive" in stop_button(text)
