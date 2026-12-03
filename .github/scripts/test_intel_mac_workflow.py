"""The Intel Mac workflow takes a macOS runner and pulls several GB of models: it must stay sparing (nightly and on
demand; never on a push)."""
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github/workflows/intel-mac.yml"


def load() -> dict:
    data = yaml.safe_load(WORKFLOW.read_text(encoding="utf-8"))
    data["on"] = data.pop(True, data.get("on"))  # YAML 1.1 reads the key `on` as True
    return data


def test_it_never_runs_on_a_push():
    assert set(load()["on"]) == {"schedule", "workflow_dispatch"}


def test_nightly_off_the_hour_and_on_demand():
    on = load()["on"]
    assert "workflow_dispatch" in on
    crons = [s["cron"] for s in on["schedule"]]
    assert len(crons) == 1 and crons[0].split()[0] not in ("0", "00", "*", "30")


def test_one_intel_runner_free_models_and_no_torch():
    jobs = load()["jobs"]
    assert list(jobs) == ["intel-mac"] and jobs["intel-mac"]["runs-on"] == "macos-15-intel"
    text = WORKFLOW.read_text(encoding="utf-8")
    assert "openrouter" not in text.lower() and "API_KEY" not in text and "secrets." not in text  # R-001: free local models
    assert "requirements-voice-intel.txt" in text and "requirements-voice.txt" not in text
    intel = (ROOT / "amika-brain/requirements-voice-intel.txt").read_text(encoding="utf-8")
    pins = [line for line in intel.splitlines() if line and not line.startswith("#")]
    assert not any(line.lower().startswith(("torch", "kokoro==", "nvidia")) for line in pins)
    assert "onnxruntime==1.23.2" in pins and all("==" in line or " @ https://" in line for line in pins)


def test_her_life_memory_is_timed_with_free_local_embedding_models_only():
    steps = load()["jobs"]["intel-mac"]["steps"]
    step = [s for s in steps if "memory_check.py" in str(s.get("run", ""))][0]
    assert step["if"] == "always()" and "--embed all-minilm,nomic-embed-text" in step["run"]
    assert "for model in all-minilm nomic-embed-text; do ollama pull" in step["run"]
