"""Every Bridge call to Ollama builds its request body here (D-72).

On a Mac in B-lite (MAC_TIER=b-lite, written by setup-mac.sh), Ollama holds one model: hers. Her brain keeps it
loaded (keep_alive -1, D-71) with her context window (amika-brain's Intel tier, num_ctx 4096). The Bridge's own calls
to that model (mail sorting, the journal, Look, the crisis guard) must ask for the same. A request's keep_alive sets
how long Ollama keeps the model after it, so one mail-sorting call with Ollama's default (5 minutes) would bring the
unload back. A different num_ctx makes Ollama load the model again, and she would read her persona again (about
100 s on a 4-core Intel runner).

Anywhere else (no MAC_TIER, another tier, or a call to a model that is not hers) each call keeps today's values.
tests/test_ollama_options.py fails when a module posts to /api/chat or /api/generate without `ollama_body`.
"""
from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Optional

B_LITE = "b-lite"
MAC_TIERS = ("", "a", "b-hybrid", B_LITE)
B_LITE_KEEP_ALIVE = "-1"  # D-71: loaded as long as Ollama runs
B_LITE_NUM_CTX = 4096  # amika-brain's Intel tier (amika_brain/hardware.py INTEL.num_ctx); a test keeps them equal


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

    @classmethod
    def from_settings(cls, settings: Any) -> "OllamaCalls":
        return cls(str(getattr(settings, "mac_tier", "") or ""), str(getattr(settings, "ollama_model", "") or ""))

    def keeps_her(self, model: str) -> bool:
        return self.mac_tier == B_LITE and same_model(model, self.her_model)


def ollama_body(calls: Optional[OllamaCalls], body: dict, keep_alive: Optional[str] = None) -> dict:
    """`body` as it goes to Ollama. Her model on B-lite: keep_alive -1 and her num_ctx. Otherwise `keep_alive` when
    the caller names one (the crisis guard's 30m), else none (Ollama's own default, as before)."""
    out = dict(body)
    if calls is not None and calls.keeps_her(str(out.get("model") or "")):
        out["keep_alive"] = B_LITE_KEEP_ALIVE
        out["options"] = {**(out.get("options") or {}), "num_ctx": B_LITE_NUM_CTX}
    elif keep_alive is not None:
        out["keep_alive"] = keep_alive
    return out
