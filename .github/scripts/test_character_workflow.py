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
    assert jobs["plan"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set != 'memory-long' && inputs.set != 'follow-up' && inputs.set != 'week' && inputs.set != 'learn-shapes' && inputs.set != 'web-act'"
    assert jobs["run"]["needs"] == "plan" and jobs["plan"]["needs"] == "pick"
    assert jobs["report"]["if"].endswith("github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set != 'memory-long' && inputs.set != 'follow-up' && inputs.set != 'week' && inputs.set != 'learn-shapes' && inputs.set != 'web-act'")
    assert jobs["week"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'week'"
    assert jobs["memory"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'memory-long'"
    assert jobs["follow"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'follow-up'"
    assert "follow-up" in load()["on"]["workflow_dispatch"]["inputs"]["set"]["options"]
    assert jobs["learn"]["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'learn-shapes'"
    assert "learn-shapes" in load()["on"]["workflow_dispatch"]["inputs"]["set"]["options"]
    # web-act: her model plans the 20 made-up website tasks; by hand only, her model only, the site on the runner
    web = jobs["web-act"]
    assert web["if"] == "github.event_name == 'workflow_dispatch' && !inputs.cost && inputs.set == 'web-act'"
    assert "web-act" in load()["on"]["workflow_dispatch"]["inputs"]["set"]["options"]
    # her model unless `models` names one pinned free GGUF (a reference run: the yes pass only, SHA-256 checked)
    steps_text = str(web["steps"])
    assert '--model "$PLANNER_NAME"' in steps_text and "qwen" not in steps_text
    assert 'echo "PLANNER_NAME=gemma3:4b"' in steps_text and "gguf_model.py create" in steps_text and "--sha256" in steps_text
    assert web["env"]["PLANNER"] == "${{ inputs.models }}"
    matrix = web["strategy"]["matrix"]["run"]
    assert "inputs.models == 'gemma3:4b'" in matrix and matrix.count('"pass"') == 8 and matrix.count('"card"') == 2
    assert matrix.split("||")[1].count('"pass":"yes"') == 2 and "card" not in matrix.split("||")[1]
    # learn-shapes: one job a brain (pick's), the Swift brain built from the frozen tree's own script, not this checkout's
    learn = jobs["learn"]
    assert learn["needs"] == "pick" and learn["strategy"]["matrix"]["mind"] == "${{ fromJson(needs.pick.outputs.models) }}"
    steps = {s.get("name", ""): s for s in learn["steps"]}
    swift = steps["The Swift brain from the frozen tree (its own learn call and store) and its mind"]
    assert swift["if"] == "env.BRAIN == 'swift'" and '"$GITHUB_WORKSPACE/at-tree/.github/scripts/swift_brain.sh"' in swift["run"]
    assert '--brain "$BRAIN" ${BRAIN_EXE:+--brain-exe "$BRAIN_EXE"}' in steps["The learn call on each line"]["run"]
    assert "paths" in load()["on"]["push"] and "testkit/evals/**" in load()["on"]["push"]["paths"]
    assert set(load()["on"]["workflow_dispatch"]["inputs"]) == {"set", "variants", "seeds", "shards", "cost", "models", "week_plants",
                                                                       "brains", "gguf", "at"}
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
    assert pulled == {("$her", "qwen2.5:7b")}  # the judge stays qwen2.5:7b whatever her model
    # her model, unless the Swift brain runs its own GGUF in llama-server (phone-eval)
    assert TEXT.count('her="$HER_MODEL"; [ "$BRAIN" = swift ] && [ "$GGUF" != ollama ] && her=""') == 4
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
    return [s for s in load()["jobs"]["pick"]["steps"] if s.get("id") == "pick"][0]["run"]


def _run_pick(models: str, plants: str = "none,memory-off,splice", brains: str = "python", gguf: str = "") -> dict:
    import json
    import os
    import subprocess
    import sys
    body = _pick_script().split("<<'PY' >> \"$GITHUB_OUTPUT\"\n", 1)[1].rsplit("PY", 1)[0]
    body = "\n".join(line[len("          "):] if line.startswith("          ") else line for line in body.splitlines())
    done = subprocess.run([sys.executable, "-c", body], capture_output=True, text=True, cwd=WORKFLOW.parents[2],
                          env={**os.environ, "MODELS": models, "PLANTS": plants, "BRAINS": brains, "GGUF": gguf})
    if done.returncode:
        return {}
    return {k: json.loads(v) for k, v in (line.split("=", 1) for line in done.stdout.splitlines())}


def test_her_models_are_plain_ollama_tags_each_with_a_slug_for_its_artifacts():
    got = _run_pick("gemma3:4b, gemma3n:e2b,qwen2.5:3b", "none")
    plain = {"url": "", "sha256": "", "like": "", "brain": "python", "gguf": ""}
    assert got["models"] == [{"model": "gemma3:4b", "slug": "gemma3-4b", **plain},
                             {"model": "gemma3n:e2b", "slug": "gemma3n-e2b", **plain},
                             {"model": "qwen2.5:3b", "slug": "qwen2-5-3b", **plain}]
    assert got["plants"] == ["none"]
    for bad in ("gemma3:4b; rm -rf /", "$(id)", "a b", "", "gemma3:4b,gemma3:4b", "https://x/y"):
        assert _run_pick(bad) == {}, bad
    assert _run_pick("gemma3:4b", "none,rotten") == {}


GGUF = "https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/d0976223747697cb51e056d85c532013931fe52e/gemma-3-4b-it-Q4_K_M.gguf"
SHA = "882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863"


def test_a_pinned_gguf_file_is_her_model_under_its_own_name_with_its_url_hash_and_template_source():
    got = _run_pick(f"gemma3:4b,phone-gemma3={GGUF}@{SHA}@gemma3:4b,bare={GGUF}@{SHA}", "none")
    assert got["models"][1] == {"model": "phone-gemma3", "slug": "phone-gemma3", "url": GGUF, "sha256": SHA, "like": "gemma3:4b",
                                 "brain": "python", "gguf": ""}
    assert got["models"][2]["like"] == "" and got["models"][2]["sha256"] == SHA
    for bad in (f"x={GGUF}", f"x={GGUF}@{SHA[:-1]}", f"x={GGUF.replace('https', 'http')}@{SHA}",
                f"x=https://example.com/a.gguf@{SHA}", f"x={GGUF}@{SHA}@$(id)", f"x={GGUF[:-5]}.bin@{SHA}",
                f"X={GGUF}@{SHA}", f"x={GGUF.replace('resolve/', 'resolve/../')}@{SHA}", f"gemma3:4b,gemma3:4b={GGUF}@{SHA}"):
        assert _run_pick(bad) == {}, bad


def test_every_job_with_her_brain_fetches_a_pinned_file_checked_or_pulls_her_tag_never_both():
    jobs = load()["jobs"]
    assert jobs["pick"]["steps"][0]["uses"] == "actions/checkout@v4"  # gguf_model.parse_spec reads the entries
    plan = jobs["plan"]["steps"][0]["run"]
    assert '"url": m["url"], "sha256": m["sha256"], "like": m["like"]' in plan
    assert jobs["run"]["env"]["HER_GGUF_SHA256"] == "${{ matrix.sha256 }}"
    for name in ("run", "memory", "follow", "week"):
        step = [s for s in jobs[name]["steps"] if "ollama serve" in str(s.get("run", ""))][0]["run"]
        assert 'gguf_model.py create --name "$HER_MODEL" --url "$HER_GGUF_URL"' in step
        assert '--sha256 "$HER_GGUF_SHA256" --like "$HER_GGUF_LIKE"' in step
        assert '[ "$model" = "$HER_MODEL" ] && [ -n "$HER_GGUF_URL" ] && continue' in step
        if name != "run":
            assert jobs[name]["env"]["HER_GGUF_URL"] == "${{ matrix.mind.url }}"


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


# ------------------------------------------------------------------------------------------------ phone-eval: the brain
SWIFT_GGUF = "https://huggingface.co/someone/gemma-3-4b-it-GGUF/resolve/main/gemma-3-4b-it-Q4_K_M.gguf@sha256:" + "ab" * 32


def test_each_brain_is_one_more_mind_against_the_first_in_the_same_window():
    got = _run_pick("gemma3:4b", "none", brains="python,python-pipe")
    assert [(m["slug"], m["brain"]) for m in got["models"]] == [("gemma3-4b", "python"), ("gemma3-4b-python-pipe", "python-pipe")]
    got = _run_pick("gemma3:4b", "none", brains="python,swift", gguf=SWIFT_GGUF)
    assert got["models"][1] == {"model": "gemma3:4b", "slug": "swift-gemma-3-4b-it-q4-k-m", "brain": "swift", "gguf": SWIFT_GGUF,
                                 "url": "", "sha256": "", "like": "", "reuse": "0"}  # the engine reads the GGUF: no Ollama model
    got = _run_pick("gemma3:4b", "none", brains="python,swift", gguf="ollama")
    assert got["models"][1]["slug"] == "gemma3-4b-swift" and got["models"][1]["gguf"] == "ollama"
    assert _run_pick("gemma3:4b", brains="swift") == {}  # no GGUF
    for bad in ("http://x/y.gguf@sha256:" + "a" * 64, SWIFT_GGUF[:-1], SWIFT_GGUF + "; id", "https://x/y.bin@sha256:" + "a" * 64):
        assert _run_pick("gemma3:4b", brains="swift", gguf=bad) == {}, bad
    assert _run_pick("gemma3:4b", brains="rust") == {} and _run_pick("gemma3:4b", brains="python,python") == {}


def test_swift_reuse_is_the_swift_brain_with_reuse_across_turns_on_in_the_same_window():
    got = _run_pick("gemma3:4b", "none", brains="python,swift,swift-reuse", gguf=SWIFT_GGUF)
    assert [(m["slug"], m["brain"], m.get("reuse")) for m in got["models"]] == [
        ("gemma3-4b", "python", None), ("swift-gemma-3-4b-it-q4-k-m", "swift", "0"),
        ("swift-reuse-gemma-3-4b-it-q4-k-m", "swift", "1")]
    assert _run_pick("gemma3:4b", brains="swift-reuse", gguf="ollama") == {}  # reuse is the phone engine's
    assert _run_pick("gemma3:4b", brains="swift-reuse") == {}  # no GGUF
    jobs = load()["jobs"]
    assert jobs["run"]["env"]["MIND_REUSE"] == "${{ matrix.reuse }}" and '"reuse": m.get("reuse", "")' in jobs["plan"]["steps"][0]["run"]
    for name in ("memory", "follow", "week"):
        assert jobs[name]["env"]["MIND_REUSE"] == "${{ matrix.mind.reuse }}"
    script = (Path(__file__).resolve().parent / "swift_brain.sh").read_text(encoding="utf-8")
    assert 'MIND_REUSE="${MIND_REUSE:-0}"' in script and "--reuse $MIND_REUSE" in script


def test_every_job_with_her_brain_runs_the_picked_brain_and_sets_the_swift_one_up_first():
    jobs = load()["jobs"]
    assert jobs["run"]["env"]["BRAIN"] == "${{ matrix.brain }}" and jobs["run"]["env"]["GGUF"] == "${{ matrix.gguf }}"
    assert '"brain": m.get("brain", "python")' in jobs["plan"]["steps"][0]["run"]
    for name in ("run", "memory", "follow", "week"):
        job = jobs[name]
        if name != "run":
            assert job["env"]["BRAIN"] == "${{ matrix.mind.brain }}" and job["env"]["GGUF"] == "${{ matrix.mind.gguf }}"
        names = [s.get("name", "") for s in job["steps"]]
        setup = names.index("The Swift brain (phone-eval) and its mind")
        assert job["steps"][setup]["if"] == "env.BRAIN == 'swift'" and job["steps"][setup]["run"] == ".github/scripts/swift_brain.sh"
        command = [s["run"] for s in job["steps"] if "python -m amika_evals.character" in str(s.get("run", ""))][0]
        assert '--brain "$BRAIN" ${BRAIN_ARGS:-} ${BRAIN_EXE:+--brain-exe "$BRAIN_EXE"}' in command
        assert names.index([n for n in names if n.startswith("Ollama on this runner")][0]) < setup  # judge first


def test_the_swift_setup_checks_the_gguf_and_runs_the_phones_engine():
    script = (Path(__file__).resolve().parent / "swift_brain.sh").read_text(encoding="utf-8")
    assert 'sha256sum -c -' in script and "swift:6.2-noble" in script and "--static-swift-stdlib" in script
    # her GGUF runs on MindLlamaEngine (phone-mind's restored-prefix path), never llama-server's one-pass prefill
    assert "amika-phone-turn-mind" in script and "tools/mind/build_llama_linux.sh" in script and "llama-server" not in script
    # the engine is this checkout's (what the lead ships), never fetched from another branch
    assert "AmikaCore/MindLlama/Package.swift" in script and "git " not in script and "fetch" not in script.replace("never\n# fetched", "")
    assert "BRAIN_EXE=" in script and not re.search(r"secrets\.|API_KEY|token", script, re.I)


def test_the_swift_setup_reads_the_brains_whole_answer_before_showing_its_first_line():
    # 47503796982: `| head -1` closed the pipe before the brain answered "bye"; its write then failed (exit 132)
    script = (Path(__file__).resolve().parent / "swift_brain.sh").read_text(encoding="utf-8")
    assert not re.search(r"\|\s*head\b", script)
    assert script.count('{"id":2,"op":"bye"}') == 2 and script.count("echo \"${out%%$'\\n'*}\"") == 2


def test_phone_names_the_phones_pinned_gguf():
    pick = "\n".join(str(s.get("run", "")) for s in load()["jobs"]["pick"]["steps"])
    # the GGUF phone-mind pins (tools/mind/fetch_test_models.sh)
    assert "gemma-3-4b-it-Q4_K_M.gguf@sha256:882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863" in pick


def test_the_report_names_each_brain_not_only_its_model():
    # 47490543858: python and python-pipe both headed "her brain: gemma3:4b"; the slug carries the brain
    report = "\n".join(str(s.get("run", "")) for s in load()["jobs"]["report"]["steps"])
    assert 'echo "# her brain: $model ($slug)"' in report
