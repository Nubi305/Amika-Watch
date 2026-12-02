"""The talk-loop workflow downloads several GB of models, so it must not run on every claude/** branch's push
(GitHub caches are per branch: each branch would pull the models again). Checks its triggers."""
from pathlib import Path

import yaml

WORKFLOW = Path(__file__).resolve().parents[1] / "workflows" / "talkloop.yml"


def load() -> dict:
    data = yaml.safe_load(WORKFLOW.read_text(encoding="utf-8"))
    data["on"] = data.pop(True, data.get("on"))  # YAML 1.1 reads the key `on` as True
    return data


def test_push_runs_only_on_main_and_the_lead_branch_and_only_for_its_paths():
    push = load()["on"]["push"]
    assert set(push["branches"]) == {"main", "claude/epic-brown-wgr4lg"}
    assert not any("*" in b for b in push["branches"])
    assert "paths" in push and ".github/workflows/talkloop.yml" in push["paths"]
    assert "testkit/**" in push["paths"] and "amika-watch-bridge/**" in push["paths"]


def test_nightly_off_the_hour_and_on_demand():
    on = load()["on"]
    assert "workflow_dispatch" in on
    crons = [s["cron"] for s in on["schedule"]]
    assert crons and all(c.split()[0] not in ("0", "00", "*", "30") for c in crons)


def test_evals_never_run_on_push():
    evals = load()["jobs"]["talk-evals"]
    assert evals["if"].replace(" ", "") == "github.event_name!='push'"
    assert "push" not in str(evals["env"]["EVAL_RUNS"])  # 3 runs on dispatch, 1 otherwise
    assert "workflow_dispatch" in evals["env"]["EVAL_RUNS"]


def test_model_caches_fall_back_to_an_older_or_the_base_branch_cache():
    for job in ("talk-loop", "talk-evals"):
        caches = [s["with"] for s in load()["jobs"][job]["steps"]
                  if str(s.get("uses", "")).startswith("actions/cache") and s["with"]["path"] == "testkit/.cache/hf"]
        assert caches and all(c.get("restore-keys") for c in caches), job
