"""learn-cost.yml: her learn call's cost on the phone's engine, Linux only, started by docs/learncost/ (phone-turn round 5)."""
from __future__ import annotations

import re
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
FLOW = yaml.safe_load((ROOT / ".github" / "workflows" / "learn-cost.yml").read_text(encoding="utf-8"))
CI = yaml.safe_load((ROOT / ".github" / "workflows" / "ci.yml").read_text(encoding="utf-8"))


def triggers(flow: dict) -> dict:
    return flow.get("on", flow.get(True))  # PyYAML reads the key `on` as True


def test_only_its_request_file_starts_it_and_ci_yml_ignores_that_push():
    push = triggers(FLOW)["push"]
    assert push["paths"] == ["docs/learncost/**"] and push["branches"] == ["claude/**"]
    assert (ROOT / "docs" / "learncost" / "RUN.md").is_file()
    assert "docs/**" in triggers(CI)["push"]["paths-ignore"]


def test_linux_only_and_bounded():
    for job in FLOW["jobs"].values():
        assert job["runs-on"].startswith("ubuntu") and job["timeout-minutes"] <= 120  # no macOS runner (R-011)


def test_her_pinned_gguf_and_the_engine_build_of_mind_yml():
    script = "\n".join(step.get("run", "") for step in FLOW["jobs"]["learn-cost"]["steps"])
    assert "tools/mind/build_llama_linux.sh" in script and "tools/mind/fetch_test_models.sh full" in script
    pinned = re.search(r"GEMMA_SHA=([0-9a-f]{64})", (ROOT / "tools" / "mind" / "fetch_test_models.sh").read_text()).group(1)
    assert f"--sha {pinned}" in script
    assert "--persona ../../amika-brain/amika_brain/persona" in script
    assert (ROOT / "tools" / "learncost" / "Package.swift").is_file()


def test_the_barge_in_measure_runs_ten_trials_on_the_same_pinned_model():
    steps = FLOW["jobs"]["learn-cost"]["steps"]
    run = next(step["run"] for step in steps if "--stop-latency" in step.get("run", ""))
    assert "--trials 10" in run and "gemma-3-4b-it-Q4_K_M.gguf" in run and '--threads "$(nproc)"' in run
    main = (ROOT / "tools" / "learncost" / "Sources" / "LearnCost" / "main.swift").read_text(encoding="utf-8")
    assert "governor.stop()" in main and "bar_ms=300" in main
