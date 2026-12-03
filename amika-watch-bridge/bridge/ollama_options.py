"""Every Bridge call to Ollama builds its request body here (D-72).

On a Mac in B-lite (MAC_TIER=b-lite, written by setup-mac.sh), Ollama holds one model: hers. Her brain keeps it
loaded (keep_alive -1, D-71) with her context window (amika-brain's Intel tier, num_ctx 4096). The Bridge's own calls
to that model (mail sorting, the journal, Look, the crisis guard) must ask for the same. A request's keep_alive sets
how long Ollama keeps the model after it, so one mail-sorting call with Ollama's default (5 minutes) would bring the
unload back. A different num_ctx or num_thread makes Ollama load the model again (they are runner options: Ollama's
server/sched.go reloadReason), and she would read her persona again (about 100 s on a 4-core Intel runner). Her
brain uses the physical core count on Intel; so does this, unless OLLAMA_NUM_THREAD names one.

Anywhere else (no MAC_TIER, another tier, or a call to a model that is not hers) each call keeps today's values.
tests/test_ollama_options.py fails when a module posts to /api/chat or /api/generate without `ollama_body`.
"""
from __future__ import annotations

import platform
import re
import subprocess  # nosec B404: one fixed command, below (docs/SECURITY.md)
from dataclasses import dataclass
from typing import Any, Optional

B_LITE = "b-lite"
MAC_TIERS = ("", "a", "b-hybrid", B_LITE)
B_LITE_KEEP_ALIVE = -1  # D-71: loaded as long as Ollama runs. A JSON number: Ollama 0.40.19 refuses the string "-1" (HTTP 400)
B_LITE_NUM_CTX = 4096  # amika-brain's Intel tier (amika_brain/hardware.py INTEL.num_ctx); a test keeps them equal


def physical_cores() -> Optional[int]:
    """As amika-brain's hardware.physical_cores (a test keeps them equal): `sysctl -n hw.physicalcpu` on a Mac,
    distinct (package, core) pairs in /proc/cpuinfo on Linux; None when it cannot be read."""
    try:
        if platform.system() == "Darwin":
            # Absolute path, fixed arguments, no shell, nothing from a request: B603 triaged in docs/SECURITY.md.
            out = subprocess.run(["/usr/sbin/sysctl", "-n", "hw.physicalcpu"],  # nosec B603
                                 capture_output=True, text=True, timeout=5)
            n = int(out.stdout.strip())
            return n if n > 0 else None
        pairs, package = set(), "0"
        with open("/proc/cpuinfo", encoding="utf-8") as f:
            for line in f:
                key, _, value = line.partition(":")
                if key.strip() == "physical id":
                    package = value.strip()
                elif key.strip() == "core id":
                    pairs.add((package, value.strip()))
        return len(pairs) or None
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def wire_keep_alive(keep_alive: Any) -> Any:
    """keep_alive as Ollama takes it (as amika-brain's ollama.wire_keep_alive): a plain number of seconds goes as a JSON
    number. Ollama 0.40.19 parses a string as a Go duration and refuses one without a unit ("-1", "300") with HTTP 400."""
    if isinstance(keep_alive, str) and re.fullmatch(r"\s*-?\d+\s*", keep_alive):
        return int(keep_alive)
    return keep_alive


def same_model(a: str, b: str) -> bool:
    """Ollama names: "gemma3:4b" and "gemma3:4b" match, "llama3.2" and "llama3.2:latest" match."""
    def norm(name: str) -> str:
        name = (name or "").strip().lower()
        return name if ":" in name else name + ":latest"
    return bool((a or "").strip()) and norm(a) == norm(b)


@dataclass(frozen=True)
class OllamaCalls:
    mac_tier: str = ""
    her_model: str = ""  # the model her brain runs: on B-lite setup-mac.sh sets OLLAMA_MODEL to it
    num_thread: Optional[int] = None  # her brain's threads on B-lite (None: not sent)

    @classmethod
    def from_settings(cls, settings: Any) -> "OllamaCalls":
        tier = str(getattr(settings, "mac_tier", "") or "")
        threads = getattr(settings, "ollama_num_thread", None) or (physical_cores() if tier == B_LITE else None)
        return cls(tier, str(getattr(settings, "ollama_model", "") or ""), threads)

    def keeps_her(self, model: str) -> bool:
        return self.mac_tier == B_LITE and same_model(model, self.her_model)


def ollama_body(calls: Optional[OllamaCalls], body: dict, keep_alive: Optional[Any] = None) -> dict:
    """`body` as it goes to Ollama. Her model on B-lite: keep_alive -1 and her num_ctx. Otherwise `keep_alive` when
    the caller names one (the crisis guard's 30m), else none (Ollama's own default, as before)."""
    out = dict(body)
    if calls is not None and calls.keeps_her(str(out.get("model") or "")):
        out["keep_alive"] = B_LITE_KEEP_ALIVE
        out["options"] = {**(out.get("options") or {}), "num_ctx": B_LITE_NUM_CTX}
        if calls.num_thread:
            out["options"]["num_thread"] = int(calls.num_thread)
    elif keep_alive is not None:
        out["keep_alive"] = keep_alive
    if "keep_alive" in out:
        out["keep_alive"] = wire_keep_alive(out["keep_alive"])
    return out
