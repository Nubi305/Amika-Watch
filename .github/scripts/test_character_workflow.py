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
    assert jobs["run"]["needs"] == "plan" and jobs["plan"]["needs"] == "pick"
    assert jobs["report"]["if"].endswith("github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set != 'memory-long' && inputs.set != 'follow-up' && inputs.set != 'week'")
    assert jobs["week"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'week'"
    assert jobs["memory"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'memory-long'"
    assert jobs["follow"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'follow-up'"
    assert "follow-up" in load()["on"]["workflow_dispatch"]["inputs"]["set"]["options"]
    assert "paths" in load()["on"]["push"] and "testkit/evals/**" in load()["on"]["push"]["paths"]
    assert set(load()["on"]["workflow_dispatch"]["inputs"]) == {"set", "variants", "seeds", "shards", "cost", "models", "week_plants"}
    assert load()["on"]["workflow_dispatch"]["inputs"]["models"]["default"] == "gemma3:4b"  # her shipped model unless asked
    assert load()["on"]["workflow_dispatch"]["inputs"]["cost"]["default"] is False
    assert jobs["cost"]["if"] == "github.event_name == 'workflow_dispatch' && inputs.cost" and "!inputs.cost" in jobs["plan"]["if"]
    assert load()["on"]["workflow_dispatch"]["inputs"]["set"]["default"] == "tune"  # the held-out set is asked for by name


def test_linux_only_and_read_only():
    jobs = load()["jobs"]
    assert all(job["runs-on"].startswith("ubuntu") for job in jobs.values())
    assert load()["permissions"] == {"contents": "read"}


def test_only_her_model_and_the_judge_and_no_key():
    pulled = {tuple(m.split()) for m in re.findall(r"for model in ([^;]+); do", TEXT)}
    assert pulled == {('"$HER_MODEL"', "qwen2.5:7b")}  # the judge stays qwen2.5:7b whatever her model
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
    assert job["strategy"]["fail-fast"] is False
    assert load()["on"]["workflow_dispatch"]["inputs"]["week_plants"]["default"] == "none,memory-off,splice"
    assert job["timeout-minutes"] <= 75
    step = [s for s in job["steps"] if "character week" in str(s.get("run", ""))][0]["run"]
    assert "^[a-z0-9][a-z0-9_-]{0,40}$" in step and '--plant "${{ matrix.plant }}"' in step
    report = load()["jobs"]["week-report"]
    assert report["needs"] == ["pick", "week"] and report["if"].startswith("always()") and "week-rescore" in str(report["steps"])


def _pick_script() -> str:
    return load()["jobs"]["pick"]["steps"][0]["run"]


def _run_pick(models: str, plants: str = "none,memory-off,splice") -> dict:
    import json
    import os
    import subprocess
    import sys
    body = _pick_script().split("<<'PY' >> \"$GITHUB_OUTPUT\"\n", 1)[1].rsplit("PY", 1)[0]
    body = "\n".join(line[len("          "):] if line.startswith("          ") else line for line in body.splitlines())
    done = subprocess.run([sys.executable, "-c", body], capture_output=True, text=True,
                          env={**os.environ, "MODELS": models, "PLANTS": plants})
    if done.returncode:
        return {}
    return {k: json.loads(v) for k, v in (line.split("=", 1) for line in done.stdout.splitlines())}


def test_her_models_are_plain_ollama_tags_each_with_a_slug_for_its_artifacts():
    got = _run_pick("gemma3:4b, gemma3n:e2b,qwen2.5:3b", "none")
    assert got["models"] == [{"model": "gemma3:4b", "slug": "gemma3-4b"}, {"model": "gemma3n:e2b", "slug": "gemma3n-e2b"},
                             {"model": "qwen2.5:3b", "slug": "qwen2-5-3b"}]
    assert got["plants"] == ["none"]
    for bad in ("gemma3:4b; rm -rf /", "$(id)", "a b", "", "gemma3:4b,gemma3:4b", "https://x/y"):
        assert _run_pick(bad) == {}, bad
    assert _run_pick("gemma3:4b", "none,rotten") == {}


def test_every_job_with_her_brain_runs_the_picked_model_and_names_its_artifacts_by_it():
    jobs = load()["jobs"]
    assert jobs["run"]["env"]["HER_MODEL"] == "${{ matrix.model }}"
    assert '--model "$HER_MODEL"' in str(jobs["run"]["steps"])
    for name in ("memory", "follow", "week"):
        job = jobs[name]
        assert "pick" in job["needs"] and job["strategy"]["matrix"]["mind"] == "${{ fromJson(needs.pick.outputs.models) }}"
        assert job["env"]["HER_MODEL"] == "${{ matrix.mind.model }}"
        assert '--model "$HER_MODEL"' in str(job["steps"])
        upload = [s for s in job["steps"] if str(s.get("uses", "")).startswith("actions/upload-artifact")][0]
        assert "${{ matrix.mind.slug }}" in upload["with"]["name"]
    assert jobs["week"]["strategy"]["matrix"]["plant"] == "${{ fromJson(needs.pick.outputs.plants) }}"
    plan = jobs["plan"]["steps"][0]["run"]
    assert "len(minds) <= 120" in plan and "m['slug']" in plan


def test_the_report_compares_each_model_with_the_first_seed_by_seed():
    step = [s for s in load()["jobs"]["report"]["steps"] if "compare" in str(s.get("run", ""))][0]["run"]
    assert '--before "$root/$first/$SET-$variant-s$seed.json"' in step and '--after "$out/$SET-$variant-s$seed.json"' in step
    assert "part-\"$slug\"-\"$variant\"-s\"$seed\"-*" in step
