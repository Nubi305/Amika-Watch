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
    assert evals["if"].replace(" ", "").startswith("github.event_name!='push'&&(")
    assert "push" not in str(evals["env"]["EVAL_RUNS"])  # 3 runs on dispatch, 1 otherwise
    assert "workflow_dispatch" in evals["env"]["EVAL_RUNS"]


def test_model_caches_fall_back_to_an_older_or_the_base_branch_cache():
    for job in ("talk-loop", "talk-evals", "day-in-life"):
        caches = [s["with"] for s in load()["jobs"][job]["steps"]
                  if str(s.get("uses", "")).startswith("actions/cache") and s["with"]["path"] == "testkit/.cache/hf"]
        assert caches and all(c.get("restore-keys") for c in caches), job


def test_the_day_in_life_never_runs_on_push_and_always_leaves_its_report():
    day = load()["jobs"]["day-in-life"]
    assert day["if"].replace(" ", "").startswith("github.event_name!='push'&&(")
    assert day["runs-on"].startswith("ubuntu")  # Linux only: it never waits on a macOS runner
    upload = [s for s in day["steps"] if str(s.get("uses", "")).startswith("actions/upload-artifact")]
    assert upload and upload[0]["if"] == "always()" and upload[0]["with"]["if-no-files-found"] == "error"
    runs = [s["run"] for s in day["steps"] if "DAY_IN_LIFE=" in s.get("run", "")]
    assert len(runs) == 2 and "DAY_IN_LIFE=stub" in runs[0] and "DAY_IN_LIFE=standin" in runs[1]


def test_on_demand_one_job_can_be_run_alone():
    data = load()
    assert set(data["on"]["workflow_dispatch"]["inputs"]["only"]["options"]) == {"all", *data["jobs"]}
    for name, job in data["jobs"].items():
        assert f"inputs.only=='{name}'" in job["if"].replace(" ", ""), name
        assert "github.event_name!='workflow_dispatch'||inputs.only=='all'" in job["if"].replace(" ", ""), name
