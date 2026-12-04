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
    # The main job; the first-word measurement (first_word: true), the crisis-guard measurement (crisis: true), her
    # tone alone (her_tone: true) and the barge-in check alone (barge_in: true), each a job of its own that runs only
    # when asked; first_word, her_tone and barge_in each skip the main job.
    assert list(jobs) == ["intel-mac", "first-word", "crisis-guard", "her-tone", "barge-in", "voice-gaps"]
    assert all(job["runs-on"] == "macos-15-intel" for job in jobs.values())
    assert jobs["crisis-guard"]["if"] == "inputs.crisis"
    # nightly (no inputs) the main job runs and none of first-word, her-tone or barge-in does
    assert jobs["intel-mac"]["if"] == "${{ !inputs.first_word && !inputs.her_tone && !inputs.barge_in && !inputs.voice_gaps }}"
    assert jobs["first-word"]["if"] == "inputs.first_word"
    assert jobs["her-tone"]["if"] == "inputs.her_tone"
    assert "ollama" not in str(jobs["her-tone"]).lower()  # Kokoro alone
    assert jobs["barge-in"]["if"] == "inputs.barge_in"
    assert jobs["voice-gaps"]["if"] == "inputs.voice_gaps"  # the gaps between her sentences alone
    assert "tools/voice_gaps.py" in str(jobs["voice-gaps"])
    text = WORKFLOW.read_text(encoding="utf-8")
    assert "openrouter" not in text.lower() and "API_KEY" not in text and "secrets." not in text  # R-001: free local models
    assert "requirements-voice-intel.txt" in text and "requirements-voice.txt" not in text
    intel = (ROOT / "amika-brain/requirements-voice-intel.txt").read_text(encoding="utf-8")
    pins = [line for line in intel.splitlines() if line and not line.startswith("#")]
    assert not any(line.lower().startswith(("torch", "kokoro==", "nvidia")) for line in pins)
    assert "onnxruntime==1.23.2" in pins and all("==" in line or " @ https://" in line for line in pins)


def test_the_look_check_runs_nightly_and_has_a_sparing_workflow_of_its_own():
    text = WORKFLOW.read_text(encoding="utf-8")
    assert "tools/look_check.py" in text
    look = ROOT / ".github/workflows/intel-look.yml"
    data = yaml.safe_load(look.read_text(encoding="utf-8"))
    on = data.pop(True, data.get("on"))
    # On demand, or a push to a Look branch that changes its own tools (a workflow off the default branch cannot be
    # dispatched); never nightly (intel-mac.yml does that), never a push elsewhere.
    assert set(on) == {"workflow_dispatch", "push"}
    assert on["push"]["branches"] == ["claude/v15-look-*"]
    assert set(on["push"]["paths"]) == {"amika-brain/tools/eyes_check.py", ".github/workflows/intel-look.yml"}
    assert list(data["jobs"]) == ["intel-look"] and data["jobs"]["intel-look"]["runs-on"] == "macos-15-intel"
    body = look.read_text(encoding="utf-8")
    assert "secrets." not in body and "openrouter" not in body.lower() and "requirements-voice.txt" not in body
    assert "OLLAMA_NUM_PARALLEL=1" in body and "OLLAMA_CONTEXT_LENGTH=4096" in body  # as setup-mac.sh on Intel

def test_her_life_memory_is_timed_with_free_local_embedding_models_only():
    steps = load()["jobs"]["intel-mac"]["steps"]
    step = [s for s in steps if "memory_check.py" in str(s.get("run", ""))][0]
    assert step["if"] == "always()" and "--embed all-minilm,nomic-embed-text" in step["run"]
    assert "for model in all-minilm nomic-embed-text; do ollama pull" in step["run"]


def test_the_crisis_guard_job_runs_ollama_as_setup_mac_does_and_never_fails_the_run():
    job = load()["jobs"]["crisis-guard"]
    step = [s for s in job["steps"] if "crisis_guard_check.py" in str(s.get("run", ""))][0]
    assert step["continue-on-error"] is True and step["timeout-minutes"] < job["timeout-minutes"]
    assert "OLLAMA_KEEP_ALIVE=-1 OLLAMA_CONTEXT_LENGTH=4096 OLLAMA_NUM_PARALLEL=1 ollama serve" in step["run"]
    assert "--notices" in step["run"] and "--turns 30" in step["run"] and "--wait-ms 1500" in step["run"]
    assert not any("crisis_guard_check.py" in str(s.get("run", "")) for s in load()["jobs"]["intel-mac"]["steps"])


def test_the_first_word_job_runs_ollama_as_setup_mac_does_and_takes_its_passes_from_an_input():
    job = load()["jobs"]["first-word"]
    step = [s for s in job["steps"] if "first_sound.py" in str(s.get("run", ""))][0]
    assert "OLLAMA_NUM_PARALLEL=1 OLLAMA_KEEP_ALIVE=-1 OLLAMA_CONTEXT_LENGTH=4096" in step["run"]
    assert "--rounds 4" in step["run"] and "tools/llama_log.py" in step["run"]
    assert job["env"]["PASSES"] == "${{ inputs.first_word_passes }}" and "${{ inputs" not in step["run"]  # no injection


def test_the_barge_in_job_cuts_eight_talks_on_her_model_as_setup_mac_runs_it_and_never_fails_the_run():
    job = load()["jobs"]["barge-in"]
    step = [s for s in job["steps"] if "barge_check.py" in str(s.get("run", ""))][0]
    assert step["continue-on-error"] is True and step["timeout-minutes"] < job["timeout-minutes"]
    assert "--rounds 8" in step["run"] and "--testing" in step["run"] and "--voice kokoro" in step["run"]
    serve = [s for s in job["steps"] if "ollama serve" in str(s.get("run", ""))][0]["run"]
    assert "OLLAMA_NUM_PARALLEL=1" in serve and "OLLAMA_CONTEXT_LENGTH=4096" in serve and "gemma3:4b" in serve
    barge = load()["on"]["workflow_dispatch"]["inputs"]["barge_in"]
    assert barge["type"] == "boolean" and barge["default"] is False
