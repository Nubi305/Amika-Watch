"""The phone bake-off workflow (docs/briefs/phone-bakeoff.md): started by hand only, one macOS job (shared runners,
R-010/R-011), CPU only with 2 threads for the proxy, every file pinned by SHA-256, free files only (R-001), no key."""
import re
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github" / "workflows" / "phone-bakeoff.yml"
TEXT = WORKFLOW.read_text(encoding="utf-8")
sys.path.insert(0, str(ROOT / "amika-brain" / "tools"))
from gguf_model import parse_spec  # noqa: E402


def load() -> dict:
    data = yaml.safe_load(TEXT)
    data["on"] = data.pop(True, data.get("on"))
    return data


def test_started_by_hand_only_read_only_and_never_two_at_once():
    assert set(load()["on"]) == {"workflow_dispatch"}
    assert load()["permissions"] == {"contents": "read"}
    assert load()["concurrency"]["cancel-in-progress"] is False
    assert not re.search(r"secrets\.|API_KEY|HF_TOKEN|openai|anthropic", TEXT, re.I)


def test_one_macos_job_the_files_in_turn_and_linux_for_the_rest():
    jobs = load()["jobs"]
    mac = [name for name, job in jobs.items() if str(job["runs-on"]).startswith("macos")]
    assert mac == ["speed"] and "strategy" not in jobs["speed"] and jobs["speed"]["runs-on"] == "macos-15"  # arm64 (M1)
    assert jobs["load"]["runs-on"].startswith("ubuntu")


def test_the_proxy_is_cpu_only_on_two_threads_her_prefix_then_250_new_tokens_and_32_written():
    step = [s for s in load()["jobs"]["speed"]["steps"] if "llama-bench" in str(s.get("name", ""))][0]["run"]
    assert '"$LLAMA_BENCH" -m "$file" -t 2 -ngl 0 -dev none -p 250 -n 32 -d 2219' in step
    assert '"$LLAMA_SERVER" -m "$file" -t 2 -ngl 0 -dev none -c 4096 -np 1 --swa-full -lv 4 --slot-save-path' in step
    assert "tools/phone_speed.py turns" in step and "tools/phone_speed.py compare --base" in step
    assert 'rm -f "$file"' in step  # one file on the runner's disk at a time


def test_every_default_file_is_pinned_public_and_the_first_is_gemma3_4b_against_ollamas_template():
    entries = [parse_spec(e) for e in load()["on"]["workflow_dispatch"]["inputs"]["files"]["default"].split(",")]
    assert all(e["url"].startswith("https://huggingface.co/") and re.fullmatch(r"[0-9a-f]{64}", e["sha256"]) for e in entries)
    assert all(re.search(r"/resolve/[0-9a-f]{40}/", e["url"]) for e in entries)  # a fixed commit, not main
    assert entries[0]["model"] == "phone-gemma3-q4km" and entries[0]["like"] == "gemma3:4b"
    assert {e["model"] for e in entries} == {"phone-gemma3-q4km", "phone-gemma3-qat", "phone-gemma4-e2b", "phone-gemma4-e4b",
                                             "phone-qwen35-4b"}


def test_llama_cpp_is_one_pinned_release_on_both_runners():
    assert load()["on"]["workflow_dispatch"]["inputs"]["llama_tag"]["default"] == "b13004"
    assert TEXT.count('amika-brain/tools/llama_release.py --tag "$LLAMA_TAG"') == 2
