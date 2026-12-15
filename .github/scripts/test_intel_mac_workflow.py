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
    assert list(jobs) == ["intel-mac", "first-word", "crisis-guard", "crisis-screen", "crisis-screen-arm", "meaning-recall-arm", "her-tone", "barge-in", "voice-gaps",
                          "fast-mind-plan", "fast-mind", "draft", "pause-set", "listen-ahead"]
    # every job on the Intel runner but the fast-mind plan, which only reads its input, and the pause set (Linux)
    # (and the phone's crisis screen, on the arm64 runner: a proxy for the iPhone's CPU)
    assert all(job["runs-on"] == "macos-15-intel" for name, job in jobs.items()
               if name not in ("fast-mind-plan", "pause-set", "crisis-screen-arm", "meaning-recall-arm"))
    assert jobs["fast-mind-plan"]["runs-on"].startswith("ubuntu") and "steps" in jobs["fast-mind-plan"]
    assert jobs["crisis-guard"]["if"] == "inputs.crisis"
    # nightly (no inputs) the main job runs and none of first-word, her-tone or barge-in does
    assert jobs["intel-mac"]["if"] == "${{ !inputs.first_word && !inputs.her_tone && !inputs.barge_in && !inputs.voice_gaps && !inputs.fast_mind && !inputs.draft && !inputs.listen_ahead && !inputs.crisis_screen && !inputs.crisis_screen_arm && !inputs.meaning_recall_arm }}"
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


def test_the_crisis_screen_job_runs_alone_with_her_model_and_pinned_files_and_never_fails_the_run():
    job = load()["jobs"]["crisis-screen"]
    assert job["if"] == "inputs.crisis_screen" and job["runs-on"] == "macos-15-intel"
    step = [s for s in job["steps"] if "crisis_screen_check.py" in str(s.get("run", ""))][0]
    assert step["continue-on-error"] is True and step["timeout-minutes"] < job["timeout-minutes"]
    assert "OLLAMA_KEEP_ALIVE=-1 OLLAMA_CONTEXT_LENGTH=4096 OLLAMA_NUM_PARALLEL=1 ollama serve" in step["run"]
    assert "tools/get_crisis_screen_model.py" in step["run"] and "--her gemma3:4b" in step["run"]
    assert "${{ inputs" not in step["run"] and "secrets." not in str(job)
    assert not any("crisis_screen_check.py" in str(s.get("run", "")) for s in load()["jobs"]["intel-mac"]["steps"])


def test_the_phone_crisis_screen_job_runs_alone_on_arm64_and_proves_the_pinned_export_and_parity():
    job = load()["jobs"]["crisis-screen-arm"]
    assert job["if"] == "inputs.crisis_screen_arm" and job["runs-on"] == "macos-15"
    text = str(job)
    assert "tools/get_crisis_screen_model.py" in text and "tools/export_crisis_screen.py" in text
    assert "-k real_export" in text  # the export's SHA-256 is the one pinned in Swift
    # Parity and the turn test (b), with the real file
    assert "CRISIS_SCREEN_FILE=" in text
    # The parity suite (memory and peak) runs alone in its process, then the rest of the screen's tests.
    alone = text.index("swift test -c release -Xswiftc -enable-testing --filter CrisisScreenParityTests 2>&1")
    rest = text.index("swift test -c release -Xswiftc -enable-testing --filter CrisisScreen --skip CrisisScreenParityTests 2>&1")
    assert alone < rest
    assert "ollama" not in text.lower() and "secrets." not in text and "${{ inputs" not in text
    # It fails the run when the parity fails (the judge), unlike the Intel measurement jobs.
    assert not any(s.get("continue-on-error") for s in job["steps"])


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


def _plan(models: str) -> list:
    import json
    import os
    import subprocess
    import sys
    script = load()["jobs"]["fast-mind-plan"]["steps"][0]["run"]
    body = script.split("<<'PY' >> \"$GITHUB_OUTPUT\"\n", 1)[1].rsplit("PY", 1)[0]
    body = "\n".join(line[len("          "):] if line.startswith("          ") else line for line in body.splitlines())
    done = subprocess.run([sys.executable, "-c", body], capture_output=True, text=True, env={**os.environ, "MODELS": models})
    return json.loads(done.stdout.split("=", 1)[1]) if done.returncode == 0 else []


def test_the_fast_mind_job_pairs_each_candidate_with_the_first_model_on_one_runner():
    assert _plan("gemma3:4b,gemma3n:e2b, qwen2.5:3b") == [
        {"base": "gemma3:4b", "cand": "gemma3n:e2b", "slug": "gemma3n-e2b"},
        {"base": "gemma3:4b", "cand": "qwen2.5:3b", "slug": "qwen2-5-3b"}]
    for bad in ("gemma3:4b", "gemma3:4b,$(id)", "gemma3:4b,a b", "gemma3:4b,gemma3:4b"):
        assert _plan(bad) == [], bad
    jobs = load()["jobs"]
    job = jobs["fast-mind"]
    assert jobs["fast-mind-plan"]["if"] == "inputs.fast_mind" and job["needs"] == "fast-mind-plan"
    assert job["strategy"]["max-parallel"] <= 2 and job["strategy"]["fail-fast"] is False  # macOS runners are scarce
    assert job["env"]["BASE"] == "${{ matrix.pair.base }}" and job["env"]["CAND"] == "${{ matrix.pair.cand }}"
    body = str(job["steps"])
    assert "${{ inputs" not in body and "${{ matrix" not in body.replace("${{ matrix.pair.slug }}", "")  # models via env only
    assert "OLLAMA_NUM_PARALLEL=1 OLLAMA_KEEP_ALIVE=-1 OLLAMA_CONTEXT_LENGTH=4096" in body  # as setup-mac.sh on Intel
    assert "--ways old" in body and "tools/first_sound.py" in body and "--no-speech" in body and "--screen" in body
    assert "--rounds 2" in body and 'order="$BASE $CAND"' in body  # two blocks each, the order flipped
    long = [s for s in job["steps"] if "first_sound.py" in str(s.get("run", ""))][0]
    assert long["if"] == "steps.screen.outputs.go == 'yes'" and long["timeout-minutes"] < job["timeout-minutes"]
    fast = load()["on"]["workflow_dispatch"]["inputs"]["fast_mind"]
    assert fast["type"] == "boolean" and fast["default"] is False


def test_the_draft_job_times_gemma3_4b_plain_and_with_each_free_draft_on_one_runner():
    job = load()["jobs"]["draft"]
    assert job["if"] == "inputs.draft" and job["runs-on"] == "macos-15-intel"
    body = str(job["steps"])
    assert " -cd " not in body and "--threads-draft" in body and "--spec-draft-n-max 16" in body  # run 47461657719: b13002 refused -cd
    assert "tools/draft_check.py" in body and "-md \"$draft\"" in body and "--port 8081" in body and "--port 8082" in body
    assert "ggml-org/gemma-3-4b-it-GGUF" in body and "gemma-3-1b-it-GGUF" in body and "gemma-3-270m-it-GGUF" in body
    assert "${{ inputs" not in body and "secrets." not in body  # R-001: free models; github.token reads a public release
    run = [s for s in job["steps"] if "draft_check.py" in str(s.get("run", ""))][0]
    assert run["timeout-minutes"] < job["timeout-minutes"]
    draft = load()["on"]["workflow_dispatch"]["inputs"]["draft"]
    assert draft["type"] == "boolean" and draft["default"] is False


def test_the_listen_ahead_jobs_judge_the_pause_set_on_linux_and_first_sound_old_and_new_on_one_intel_runner():
    jobs = load()["jobs"]
    pause, listen = jobs["pause-set"], jobs["listen-ahead"]
    assert pause["if"] == listen["if"] == "inputs.listen_ahead"
    assert pause["runs-on"].startswith("ubuntu") and pause["container"].startswith("swift:")  # no macOS runner for it
    body = str(pause["steps"])
    assert "tools/pause_set.py make" in body and "PAUSE_SET_DIR=" in body and "--filter PauseSetReplay" in body
    assert "tools/pause_set.py judge" in body and "--ear base.en" in body and "requirements-voice-intel.txt" in body
    assert listen["runs-on"] == "macos-15-intel"
    body = str(listen["steps"])
    assert "--listen both" in body and "--rounds 8" in body and "tools/first_sound.py" in body
    # Measured as shipped: his Mac does not renice Ollama (F-mac-43), so neither does the job (round 2 missed, F-voice-15)
    assert "--nice-new" not in body
    assert "OLLAMA_NUM_PARALLEL=1 OLLAMA_KEEP_ALIVE=-1 OLLAMA_CONTEXT_LENGTH=4096 OLLAMA_DEBUG=1" in body
    assert "tools/llama_log.py" in body and "--first-sound" in body  # the tokens each Talk read after the cache
    assert "${{ inputs" not in body and "secrets." not in body
    run = [s for s in listen["steps"] if "first_sound.py" in str(s.get("run", ""))][0]
    assert run["timeout-minutes"] < listen["timeout-minutes"]
    flag = load()["on"]["workflow_dispatch"]["inputs"]["listen_ahead"]
    assert flag["type"] == "boolean" and flag["default"] is False


def test_amika_brains_tests_leave_out_only_the_one_that_needs_the_bridge_and_it_runs_with_the_bridge():
    # Scheduled run 47552362990: test_context_vectors_are_current imports bridge.moments (fastapi), not in this set.
    steps = load()["jobs"]["intel-mac"]["steps"]
    run = next(s["run"] for s in steps if s.get("name", "").startswith("amika-brain's tests on macOS x86_64"))
    assert "--deselect tests/test_brain_swift.py::test_context_vectors_are_current" in run
    assert run.count("--deselect") == 1 and "-k " not in run
    brain = (ROOT / ".github/workflows/amika-brain.yml").read_text(encoding="utf-8")
    with_bridge = brain.split("\n  with-the-bridge:\n", 1)[1]
    line = next(l for l in with_bridge.splitlines() if "python -m pytest amika-brain/tests" in l)
    assert "--deselect" not in line and "-k " not in line


def test_the_meaning_recall_job_measures_alone_on_arm64_in_release_with_both_files_and_prints_its_lines():
    job = load()["jobs"]["meaning-recall-arm"]
    assert job["if"] == "inputs.meaning_recall_arm" and job["runs-on"] == "macos-15"
    assert load()["on"]["workflow_dispatch"]["inputs"]["meaning_recall_arm"]["default"] is False
    text = str(job)
    # Both real files made here, each checked: the screen's export against Swift's pin, the factors as the app's
    assert "tools/export_crisis_screen.py" in text and "-k real_export" in text
    assert ".github/scripts/build_meaning_factors.sh" in text
    assert "CRISIS_SCREEN_FILE=" in text and "MEANING_FACTORS_FILE=" in text
    # Release (the suite is off in debug), its lines printed by the step itself, not behind swift_test_watch.sh
    assert "swift test -c release -Xswiftc -enable-testing --filter MeaningRecallTiming" in text
    assert "swift_test_watch" not in text
    assert 'grep -E "^MEANING_RECALL_"' in text and "not measured on Apple hardware" in text
    assert "ollama" not in text.lower() and "secrets." not in text and "${{ inputs" not in text


def test_meaning_recall_is_never_in_cis_gate():
    ci = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
    assert "MeaningRecallTiming" not in ci and "meaning_recall_arm" not in ci


def test_the_nightly_job_has_room_for_every_step_it_runs():
    # Three nightly runs in a row were cancelled at 120 minutes before the memory step and the numbers were written.
    assert load()["jobs"]["intel-mac"]["timeout-minutes"] >= 180
