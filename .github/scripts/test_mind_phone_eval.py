"""mind.yml's phone-eval job (the lead's decision): AmikaCore/PhoneEval's tests in CI, on llama.cpp built from the pin."""
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]


def load():
    return yaml.safe_load((ROOT / ".github/workflows/mind.yml").read_text(encoding="utf-8"))


def test_phone_eval_job_builds_llama_then_runs_phone_evals_tests():
    job = load()["jobs"]["phone-eval"]
    assert job["needs"] == "plan" and job["if"] == "contains(needs.plan.outputs.jobs, ',phone-eval,')"
    assert job["runs-on"] == "ubuntu-24.04" and job["container"] == "swift:6.2-noble"  # Linux only, never a macOS runner
    runs = [str(s.get("run", "")) for s in job["steps"]]
    built = next(i for i, r in enumerate(runs) if r.strip() == "tools/mind/build_llama_linux.sh")
    tested = next(i for i, r in enumerate(runs) if "cd AmikaCore/PhoneEval && swift test" in r)
    assert built < tested
    # libllama's RUNPATH names a build folder that is gone: the test binary finds libggml only through this
    assert 'export LD_LIBRARY_PATH="$PWD/AmikaCore/MindLlama/.llama/lib"' in runs[tested]
    # a failing swift test fails the step through its pipe (the workflow's shell is bash: -eo pipefail)
    assert load()["defaults"]["run"]["shell"] == "bash"


def test_phone_eval_job_is_appended_after_phone_minds_jobs():
    assert list(load()["jobs"])[-1] == "phone-eval"
    assert (ROOT / "AmikaCore/PhoneEval/Package.swift").is_file()
