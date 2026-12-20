"""lint_plists: duplicate keys are caught (plistlib alone keeps the last one silently)."""
from pathlib import Path

import lint_plists

ROOT = Path(__file__).resolve().parents[2]
PLIST = b"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>NSSpeechRecognitionUsageDescription</key><string>first text, lost</string>
<key>Nested</key><dict><key>a</key><true/><key>b</key><true/></dict>
<key>NSSpeechRecognitionUsageDescription</key><string>second text, kept</string>
</dict></plist>"""


def test_a_key_twice_in_one_dict_is_reported_once():
    assert lint_plists.duplicate_keys(PLIST) == ["NSSpeechRecognitionUsageDescription"]


def test_the_same_key_in_different_dicts_is_fine():
    two = PLIST.replace(b"<key>NSSpeechRecognitionUsageDescription</key><string>second text, kept</string>\n", b"")
    two = two.replace(b"<key>b</key>", b"<key>NSSpeechRecognitionUsageDescription</key>")
    assert lint_plists.duplicate_keys(two) == []


def test_the_repository_plists_pass():
    assert lint_plists.lint(ROOT) == []


# --- cross-target and Health disclaimer (spec 17.1, 18.6, 16.15): planted in a temp copy ---------------------------
import shutil  # noqa: E402

import pytest  # noqa: E402

PLIST_DIRS = ["AmikaPhone", "AmikaWatch", "AmikaComplication", "AmikaWidgets", "AmikaShare", "AmikaMac"]


@pytest.fixture
def repo(tmp_path):
    for d in PLIST_DIRS:
        (tmp_path / d).mkdir()
        shutil.copy(ROOT / d / "Info.plist", tmp_path / d / "Info.plist")
    shutil.copytree(ROOT / "Config", tmp_path / "Config")
    shutil.copy(ROOT / "project.yml", tmp_path / "project.yml")
    return tmp_path


def edit(root, path, old, new):
    f = root / path
    assert old in f.read_text(), f"{old!r} not in {path}: update this test"
    f.write_text(f.read_text().replace(old, new, 1))


def test_the_copy_passes(repo):
    assert lint_plists.lint(repo) == []


def test_a_watch_bundle_id_outside_the_phone_prefix_fails(repo):
    edit(repo, "project.yml", "$(AMIKA_BUNDLE_PREFIX).amikawatch.watchkitapp\n", "$(AMIKA_BUNDLE_PREFIX).amika.watch\n")
    assert any("AmikaWatch PRODUCT_BUNDLE_IDENTIFIER" in p for p in lint_plists.lint(repo))


def test_a_complication_id_not_under_the_watch_app_fails(repo):  # D-011: Apple rejects it otherwise
    edit(repo, "project.yml", ".amikawatch.watchkitapp.faces", ".amikawatch.faces")
    assert any("AmikaComplication PRODUCT_BUNDLE_IDENTIFIER" in p for p in lint_plists.lint(repo))


def test_a_different_app_group_in_one_entitlements_file_fails(repo):
    edit(repo, "Config/Entitlements/AmikaWidgets.entitlements", "group.$(AMIKA_BUNDLE_PREFIX).amikawatch",
         "group.$(AMIKA_BUNDLE_PREFIX).widgets")
    assert any("AmikaWidgets.entitlements: application-groups" in p for p in lint_plists.lint(repo))


def test_a_different_app_group_in_one_info_plist_fails(repo):
    edit(repo, "AmikaComplication/Info.plist", "group.$(AMIKA_BUNDLE_PREFIX).amikawatch", "group.other")
    assert any("AmikaComplication/Info.plist: AmikaAppGroup" in p for p in lint_plists.lint(repo))


def test_a_wrong_companion_id_fails(repo):
    edit(repo, "AmikaWatch/Info.plist", "<string>$(AMIKA_BUNDLE_PREFIX).amikawatch</string>",
         "<string>com.someone.amikawatch</string>")
    assert any("WKCompanionAppBundleIdentifier" in p for p in lint_plists.lint(repo))


def test_entitlements_wired_to_the_wrong_target_fails(repo):
    edit(repo, "project.yml", "Config/Entitlements/AmikaWatch.entitlements", "Config/Entitlements/AmikaPhone.entitlements")
    assert any("AmikaWatch CODE_SIGN_ENTITLEMENTS" in p for p in lint_plists.lint(repo))


def test_a_duplicate_key_in_entitlements_fails(repo):
    edit(repo, "Config/Entitlements/AmikaPhone.entitlements", "<dict>",
         "<dict>\n\t<key>com.apple.security.application-groups</key>\n\t<array/>")
    assert any("AmikaPhone.entitlements: com.apple.security.application-groups appears twice" in p
               for p in lint_plists.lint(repo))


@pytest.mark.parametrize("target", ["AmikaPhone", "AmikaWatch"])
def test_a_health_string_without_the_disclaimer_fails(repo, target):
    import re
    f = repo / target / "Info.plist"
    text, n = re.subn(r"(<key>NSHealthShareUsageDescription</key>\s*<string>)[^<]*(</string>)",
                      r"\1So Amika knows your heart rate and whether you are in a workout.\2", f.read_text())
    assert n == 1, "NSHealthShareUsageDescription not found: update this test"
    f.write_text(text)
    assert any(f"{target}/Info.plist: NSHealthShareUsageDescription must say" in p for p in lint_plists.lint(repo))


# --- purpose strings (store-ready step 1, HIG 2): every *UsageDescription says what, when, and passes the floor ---
@pytest.mark.parametrize("target,old", [
    ("AmikaPhone", "Amika needs mic to hear you"),
    ("AmikaWatch", "Amika needs mic to hear you"),
])
def test_the_old_vague_mic_string_fails_the_floor(repo, target, old):
    import re
    f = repo / target / "Info.plist"
    text, n = re.subn(r"(<key>NSMicrophoneUsageDescription</key>\s*<string>)[^<]*(</string>)", rf"\g<1>{old}\2",
                      f.read_text())
    assert n == 1, "NSMicrophoneUsageDescription not found: update this test"
    f.write_text(text)
    problems = lint_plists.lint(repo)
    assert f"{target}/Info.plist: NSMicrophoneUsageDescription is 27 characters, under the 70 floor: say what she " \
           "uses it for, when, and where it stays" in problems


def test_a_long_string_with_no_when_clause_fails(repo):
    import re
    f = repo / "AmikaPhone" / "Info.plist"
    old = "Amika does not write health data; iOS asks for this text alongside reading, which is all she ever does."
    text, n = re.subn(r"(<key>NSHealthUpdateUsageDescription</key>\s*<string>)[^<]*(</string>)", rf"\g<1>{old}\2",
                      f.read_text())
    assert n == 1
    f.write_text(text)
    problems = lint_plists.lint(repo)
    assert "AmikaPhone/Info.plist: NSHealthUpdateUsageDescription has no 'when' clause (when, while, only if, if you, " \
           "each time)" in problems
    assert not any("NSHealthUpdateUsageDescription is" in p for p in problems)  # long enough: only the clause fails


def test_a_temporary_location_entry_is_checked_too(repo):
    edit(repo, "AmikaPhone/Info.plist", "A place reminder needs Precise Location to ring when you arrive or leave.",
         "Precise location.")
    problems = lint_plists.lint(repo)
    assert any("NSLocationTemporaryUsageDescriptionDictionary/PlaceReminders is" in p for p in problems)


def test_every_purpose_string_in_the_repository_is_found():
    """The check reads every Info.plist: the four strings this step rewrote are among what it checks."""
    import plistlib
    seen = {(path.parent.name, key) for path in ROOT.glob("*/Info.plist")
            for key, _ in lint_plists.purpose_texts(plistlib.loads(path.read_bytes()))}
    for wanted in [("AmikaPhone", "NSMicrophoneUsageDescription"), ("AmikaWatch", "NSMicrophoneUsageDescription"),
                   ("AmikaPhone", "NSLocalNetworkUsageDescription"), ("AmikaPhone", "NSHealthUpdateUsageDescription"),
                   ("AmikaWatch", "NSHealthUpdateUsageDescription"), ("AmikaMac", "NSMicrophoneUsageDescription")]:
        assert wanted in seen
