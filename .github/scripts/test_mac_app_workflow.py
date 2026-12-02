"""The Mac app's workflow uses macOS runners, the scarce part: it must not run on every claude/** branch, and the lead
branch only gets the build check (docs/MAC_APP.md)."""
from pathlib import Path

import yaml

WORKFLOW = Path(__file__).resolve().parents[1] / "workflows" / "mac-app.yml"
LEAD = "claude/epic-brown-wgr4lg"


def load() -> dict:
    data = yaml.safe_load(WORKFLOW.read_text(encoding="utf-8"))
    data["on"] = data.pop(True, data.get("on"))  # YAML 1.1 reads the key `on` as True
    return data


def test_runs_on_demand_and_only_on_named_branches_for_its_own_paths():
    on = load()["on"]
    assert "workflow_dispatch" in on
    push = on["push"]
    assert {"main", LEAD} <= set(push["branches"])
    assert not any("*" in b for b in push["branches"])
    assert "AmikaMac/**" in push["paths"] and "project.yml" in push["paths"]
    assert not any(p.startswith(("docs", "memory", "amika-watch-bridge")) for p in push["paths"])


def test_the_lead_branch_builds_but_does_not_run_the_ui_tests():
    steps = load()["jobs"]["mac"]["steps"]
    build = next(s for s in steps if s.get("name") == "Build AmikaMac")
    tests = next(s for s in steps if s.get("name", "").startswith("UI tests"))
    assert "if" not in build
    assert LEAD in tests["if"] and "!=" in tests["if"]


def test_one_macos_job_with_a_time_limit():
    jobs = load()["jobs"]
    assert list(jobs) == ["mac"]
    assert jobs["mac"]["runs-on"].startswith("macos") and jobs["mac"]["timeout-minutes"] <= 60


def test_built_with_the_users_toolchain_for_macos_sequoia():
    """D-61: the user's Mac cannot run macOS Tahoe, so the app targets macOS 15.0 and CI uses the Xcode 26.3 runner."""
    assert load()["jobs"]["mac"]["runs-on"] == "macos-15"
    project = yaml.safe_load((WORKFLOW.parents[2] / "project.yml").read_text(encoding="utf-8"))
    assert project["options"]["deploymentTarget"]["macOS"] == "15.0"
    assert "deploymentTarget" not in project["targets"]["AmikaMac"]
