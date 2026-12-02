"""check_ipa on fake .ipa files (zips built here), and ipa.yml's shape. No Xcode: the real archive runs in ipa.yml."""
import plistlib
import re
import zipfile
from pathlib import Path

import pytest

import check_ipa

ROOT = Path(__file__).resolve().parents[2]
APP = "Payload/Amika.app"
WATCH = f"{APP}/Watch/Amika.app"


def bundle(files, path, executable, **extra):
    files[f"{path}/Info.plist"] = plistlib.dumps({"CFBundleExecutable": executable,
                                                  "CFBundleIdentifier": "com.example.amikawatch", **extra})
    files[f"{path}/{executable}"] = b"\xcf\xfa\xed\xfe"


def good():
    files = {}
    bundle(files, APP, "Amika")
    bundle(files, f"{APP}/PlugIns/AmikaWidgets.appex", "AmikaWidgets",
           NSExtension={"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"})
    bundle(files, WATCH, "Amika", WKApplication=True)
    bundle(files, f"{WATCH}/PlugIns/AmikaComplication.appex", "AmikaComplication",
           NSExtension={"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"})
    files[f"{APP}/Assets.car"] = b"car"
    return files


def ipa(tmp_path, files, name="Amika-unsigned.ipa"):
    path = tmp_path / name
    with zipfile.ZipFile(path, "w") as z:
        for entry, data in files.items():
            z.writestr(entry, data)
    return str(path)


def problems(tmp_path, files):
    return check_ipa.check_ipa(ipa(tmp_path, files))[0]


def test_a_complete_ipa_passes_and_lists_both_apps_and_extensions(tmp_path, capsys):
    path = ipa(tmp_path, good())
    assert check_ipa.main([path]) == 0
    out = capsys.readouterr().out
    assert "iPhone app  Payload/Amika.app" in out and "Watch app   Payload/Amika.app/Watch/Amika.app" in out
    assert "AmikaWidgets.appex" in out and "AmikaComplication.appex" in out and "ok" in out


def test_no_payload_app_or_no_info_plist_fails(tmp_path):
    assert any("exactly one Payload/*.app" in p for p in problems(tmp_path, {"Payload/readme.txt": b"x"}))
    files = good()
    del files[f"{APP}/Info.plist"]
    assert any("Payload/Amika.app/Info.plist is missing" in p for p in problems(tmp_path, files))


def test_two_apps_in_payload_fail(tmp_path):
    files = good()
    bundle(files, "Payload/Other.app", "Other")
    assert any("exactly one" in p for p in problems(tmp_path, files))


def test_a_missing_watch_app_fails(tmp_path):
    files = {k: v for k, v in good().items() if "/Watch/" not in k}
    assert any("no Watch app" in p for p in problems(tmp_path, files))


def test_a_watch_app_without_wkapplication_fails(tmp_path):
    files = good()
    bundle(files, WATCH, "Amika")  # Info.plist rewritten without WKApplication
    assert any("WKApplication" in p for p in problems(tmp_path, files))


@pytest.mark.parametrize("which", ["/PlugIns/AmikaWidgets.appex/", "/PlugIns/AmikaComplication.appex/"])
def test_a_missing_extension_fails(tmp_path, which):
    files = {k: v for k, v in good().items() if which not in k}
    assert any("no app extension" in p for p in problems(tmp_path, files))


def test_an_extension_without_an_extension_point_fails(tmp_path):
    files = good()
    bundle(files, f"{APP}/PlugIns/AmikaWidgets.appex", "AmikaWidgets")
    assert any("NSExtensionPointIdentifier" in p for p in problems(tmp_path, files))


def test_a_missing_executable_and_an_unfilled_build_variable_fail(tmp_path):
    files = good()
    del files[f"{WATCH}/Amika"]
    files[f"{APP}/Info.plist"] = plistlib.dumps({"CFBundleExecutable": "Amika",
                                                 "CFBundleIdentifier": "$(PRODUCT_BUNDLE_IDENTIFIER)"})
    found = problems(tmp_path, files)
    assert any("executable 'Amika'" in p and "Watch" in p for p in found)
    assert any("$(PRODUCT_BUNDLE_IDENTIFIER)" in p for p in found)


@pytest.mark.parametrize("private", [f"{APP}/PrivateAssets.xcassets/amika_idle.png", f"{APP}/.env",
                                     f"{APP}/embedded.mobileprovision"])
def test_nothing_private_may_ship(tmp_path, private):
    files = good()
    files[private] = b"secret"
    assert any("private file" in p for p in problems(tmp_path, files))


def test_not_a_zip_fails_and_main_exits_1(tmp_path, capsys):
    bad = tmp_path / "x.ipa"
    bad.write_bytes(b"nope")
    assert check_ipa.main([str(bad)]) == 1
    assert "not a readable .ipa" in capsys.readouterr().err
    assert check_ipa.main([]) == 2


# ---------------------------------------------------------------- the workflow that makes it

WORKFLOW = (ROOT / ".github/workflows/ipa.yml").read_text()


def test_ipa_workflow_builds_by_hand_on_main_or_when_it_changes_itself():
    on = WORKFLOW[WORKFLOW.index("\non:"):WORKFLOW.index("\nconcurrency:")]
    assert "workflow_dispatch:" in on and "bundle_prefix:" in on
    assert 'branches: [main, "claude/**"]' in on and "paths:" not in on  # a paths filter would skip main too
    gate = WORKFLOW[WORKFLOW.index("\n  gate:"):WORKFLOW.index("\n  ipa:")]
    assert "runs-on: ubuntu" in gate
    assert '[ "$EVENT" = workflow_dispatch ] || [ "$REF" = refs/heads/main ]' in gate
    assert "ipa\\.yml" in gate and "check_ipa\\.py" in gate and "Amika" not in gate  # app pushes: no macOS minutes
    job = WORKFLOW[WORKFLOW.index("\n  ipa:"):]
    assert "needs: gate" in job and "if: needs.gate.outputs.build == 'true'" in job and "runs-on: macos" in job


def test_the_gate_decides_as_documented(tmp_path):
    import subprocess
    gate = WORKFLOW[WORKFLOW.index("        run: |\n          build=false"):WORKFLOW.index("\n  ipa:")]
    script = "\n".join(line[10:] for line in gate.splitlines()[1:])
    repo = tmp_path / "r"
    run = lambda *a: subprocess.run(a, cwd=repo, capture_output=True, text=True, check=True).stdout.strip()  # noqa: E731
    repo.mkdir()
    run("git", "init", "-q")
    run("git", "-c", "user.email=a@b", "-c", "user.name=a", "commit", "-q", "--allow-empty", "-m", "a")
    first = run("git", "rev-parse", "HEAD")
    (repo / "x.swift").write_text("x")
    run("git", "add", "-A")
    run("git", "-c", "user.email=a@b", "-c", "user.name=a", "commit", "-q", "-m", "b")
    second = run("git", "rev-parse", "HEAD")
    (repo / ".github/workflows").mkdir(parents=True)
    (repo / ".github/workflows/ipa.yml").write_text("x")
    run("git", "add", "-A")
    run("git", "-c", "user.email=a@b", "-c", "user.name=a", "commit", "-q", "-m", "c")
    third = run("git", "rev-parse", "HEAD")

    def decide(event, ref, before, sha):
        out = tmp_path / "out"
        out.write_text("")
        env = {"EVENT": event, "REF": ref, "BEFORE": before, "GITHUB_SHA": sha, "GITHUB_OUTPUT": str(out),
               "PATH": "/usr/bin:/bin"}
        subprocess.run(["bash", "-e", "-c", script], cwd=repo, env=env, check=True, capture_output=True)
        return out.read_text().strip()

    assert decide("push", "refs/heads/main", first, second) == "build=true"
    assert decide("workflow_dispatch", "refs/heads/claude/x", "", second) == "build=true"
    assert decide("push", "refs/heads/claude/x", first, second) == "build=false"  # an app change on a branch
    assert decide("push", "refs/heads/claude/x", second, third) == "build=true"  # the workflow itself changed
    assert decide("push", "refs/heads/claude/x", "0" * 40, third) == "build=false"  # a new branch


def test_ipa_workflow_archives_unsigned_checks_and_uploads_for_7_days():
    assert "xcodegen" in WORKFLOW
    assert "xcodebuild archive" in WORKFLOW and "-scheme AmikaPhone" in WORKFLOW
    assert "-destination 'generic/platform=iOS'" in WORKFLOW and "CODE_SIGNING_ALLOWED=NO" in WORKFLOW
    assert "Payload" in WORKFLOW and "Amika-unsigned.ipa" in WORKFLOW and "unzip -l Amika-unsigned.ipa" in WORKFLOW
    assert WORKFLOW.index("check_ipa.py Amika-unsigned.ipa") < WORKFLOW.index("actions/upload-artifact")
    assert "retention-days: 7" in WORKFLOW and "if-no-files-found: error" in WORKFLOW
    # the prefix comes from the input, then the repository variable; it reaches the script as an env var only
    assert "inputs.bundle_prefix || vars.AMIKA_BUNDLE_PREFIX" in WORKFLOW
    assert "${{ inputs.bundle_prefix }}" not in WORKFLOW.split("env:", 1)[1]
    assert "secrets." not in WORKFLOW  # no key, no team, no signing identity in a public artifact


def test_ci_yml_is_left_alone_and_the_bridge_job_runs_these_tests():
    ci = (ROOT / ".github/workflows/ci.yml").read_text()
    assert "ipa.yml" not in ci and "check_ipa" not in ci and "Amika-unsigned" not in ci
    assert "python -m pytest .github/scripts" in ci


def test_ipa_workflow_is_valid_yaml_with_the_expected_jobs():
    # A YAML error makes GitHub fail the run with no jobs at all (it happened: a ": " in a plain `run:` scalar).
    yaml = pytest.importorskip("yaml")
    data = yaml.safe_load(WORKFLOW)
    assert set(data["jobs"]) == {"gate", "ipa"}
    on = data[True] if True in data else data["on"]  # YAML 1.1 reads the key `on` as True
    assert "workflow_dispatch" in on and "push" in on
    for step in data["jobs"]["ipa"]["steps"]:
        assert isinstance(step.get("run", ""), str)
