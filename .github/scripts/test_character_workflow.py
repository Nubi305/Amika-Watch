"""The character workflow (docs/CHARACTER.md) pulls 8 GB of models for every job, so the measure is started by hand
only (a push runs just its tests, with no model); and
it may use free local models only (rule R-001). Checks its triggers and what it pulls."""
import re
from pathlib import Path

import yaml

WORKFLOW = Path(__file__).resolve().parents[1] / "workflows" / "character.yml"
TEXT = WORKFLOW.read_text(encoding="utf-8")


def load() -> dict:
    data = yaml.safe_load(TEXT)
    data["on"] = data.pop(True, data.get("on"))  # YAML 1.1 reads the key `on` as True
    return data


def test_the_measure_is_started_by_hand_only_and_a_push_runs_only_the_tests():
    assert set(load()["on"]) == {"workflow_dispatch", "push"}
    jobs = load()["jobs"]
    assert jobs["tests"]["if"] == "github.event_name == 'push'"
    assert "ollama" not in str(jobs["tests"]["steps"]).replace("test_ollama.py", "").lower()
    assert jobs["plan"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set != 'memory-long' && inputs.set != 'follow-up' && inputs.set != 'week'"
    assert jobs["run"]["needs"] == "plan"
    assert jobs["report"]["if"].endswith("github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set != 'memory-long' && inputs.set != 'follow-up' && inputs.set != 'week'")
    assert jobs["week"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'week'"
    assert jobs["memory"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'memory-long'"
    assert jobs["follow"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'follow-up'"
    assert "follow-up" in load()["on"]["workflow_dispatch"]["inputs"]["set"]["options"]
    assert "paths" in load()["on"]["push"] and "testkit/evals/**" in load()["on"]["push"]["paths"]
    assert set(load()["on"]["workflow_dispatch"]["inputs"]) == {"set", "variants", "seeds", "shards", "cost"}
    assert load()["on"]["workflow_dispatch"]["inputs"]["cost"]["default"] is False
    assert jobs["cost"]["if"] == "github.event_name == 'workflow_dispatch' && inputs.cost" and "!inputs.cost" in jobs["plan"]["if"]
    assert load()["on"]["workflow_dispatch"]["inputs"]["set"]["default"] == "tune"  # the held-out set is asked for by name


def test_linux_only_and_read_only():
    jobs = load()["jobs"]
    assert all(job["runs-on"].startswith("ubuntu") for job in jobs.values())
    assert load()["permissions"] == {"contents": "read"}


def test_only_the_two_free_local_models_and_no_key():
    pulled = {tuple(m.split()) for m in re.findall(r"for model in ([^;]+); do", TEXT)}
    assert pulled == {("gemma3:4b", "qwen2.5:7b")}
    assert set(re.findall(r"ollama pull (\S+)", TEXT)) == {'"$model"', "gemma3:4b"}  # the cost job: her model only
    assert not re.search(r"secrets\.|API_KEY|openrouter|openai\.com|anthropic", TEXT, re.I)
    assert "actions/cache" not in TEXT  # 8 GB would push the other workflows' models out of the repository's cache


def test_every_part_and_the_merged_report_are_kept():
    jobs = load()["jobs"]
    part = [s for s in jobs["run"]["steps"] if str(s.get("uses", "")).startswith("actions/upload-artifact")][0]
    assert part["if"] == "always()" and part["with"]["if-no-files-found"] == "error"
    assert jobs["report"]["if"].startswith("always()") and jobs["run"]["strategy"]["fail-fast"] is False
    whole = [s for s in jobs["report"]["steps"] if str(s.get("uses", "")).startswith("actions/upload-artifact")][0]
    assert whole["with"]["name"] == "character-${{ inputs.set }}"


def test_the_plan_refuses_a_variant_name_that_is_not_a_plain_folder_name():
    script = load()["jobs"]["plan"]["steps"][0]["run"]
    assert 're.fullmatch(r"[a-z0-9][a-z0-9_-]{0,40}", v)' in script
    run = [s for s in load()["jobs"]["run"]["steps"] if "amika_evals.character run" in str(s.get("run", ""))][0]["run"]
    assert '--variant "${{ matrix.variant }}"' in run and '--set "${{ inputs.set }}"' in run


def test_memory_long_runs_one_plain_variant_on_each_seed_with_learning_off_and_on():
    job = load()["jobs"]["memory"]
    assert job["strategy"]["matrix"]["learn"] == ["off", "on"] and job["strategy"]["fail-fast"] is False
    step = [s for s in job["steps"] if "memory-long" in str(s.get("run", ""))][0]["run"]
    assert "^[a-z0-9][a-z0-9_-]{0,40}$" in step and '--learn "${{ matrix.learn }}"' in step


def test_week_runs_one_plain_variant_on_each_seed_with_the_healthy_brain_and_both_plants():
    job = load()["jobs"]["week"]
    assert job["strategy"]["matrix"]["plant"] == ["none", "memory-off", "splice"] and job["strategy"]["fail-fast"] is False
    assert job["timeout-minutes"] <= 75
    step = [s for s in job["steps"] if "character week" in str(s.get("run", ""))][0]["run"]
    assert "^[a-z0-9][a-z0-9_-]{0,40}$" in step and '--plant "${{ matrix.plant }}"' in step
    report = load()["jobs"]["week-report"]
    assert report["needs"] == "week" and report["if"].startswith("always()") and "week-rescore" in str(report["steps"])
