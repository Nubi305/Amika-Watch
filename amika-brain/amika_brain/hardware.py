"""Which model fits this Mac (docs/OPENAMIKA_ON_MAC.md).

The model is picked from the Mac's memory: beside it run macOS (~4-6 GB), her ears, her voice (OpenAmika's voice
server is the big one, ~3-4 GB) and the Bridge. The sizes are Ollama's 4-bit downloads as its library listed them when
this was written; nothing here was run on a Mac and the registry could not be reached from the build machine, so the
tags and sizes are NOT checked (README.md, "Not measured"). `AMIKA_BRAIN_MODEL` overrides the pick.
"""
from __future__ import annotations

import os
import platform
import subprocess
from dataclasses import asdict, dataclass
from typing import Optional


@dataclass(frozen=True)
class Tier:
    name: str        # "8 GB", "16 GB", "24 GB", "32 GB+"
    model: str       # an Ollama tag; a free, open-weights model (rule R-001)
    num_ctx: int
    route: str       # "B-lite" (Kokoro voice) or "B-hybrid" (OpenAmika's own voice server when it is installed)
    note: str
    learn: bool = True   # may the model also pick out facts in idle moments? Not on a CPU-only Mac (see INTEL)

    def as_dict(self) -> dict:
        return asdict(self)


TIERS = (
    Tier("8 GB", "gemma3:4b", 4096, "B-lite",
         "A 4B model and the Kokoro voice. OpenAmika's own voice server does not fit beside it."),
    Tier("16 GB", "qwen3:8b", 8192, "B-hybrid",
         "An 8B model; her own voice when OpenAmika's voice server is installed, else Kokoro."),
    Tier("24 GB", "gemma3:12b", 8192, "B-hybrid",
         "A 12B model; her own voice when OpenAmika's voice server is installed, else Kokoro."),
    Tier("32 GB+", "gemma3:12b", 8192, "B-hybrid",
         "This Mac can run real OpenAmika with a 26B+ model (Option A in docs/OPENAMIKA_ON_MAC.md): her full self. "
         "amika-brain works here too, with a 12B model."),
)


# An Intel Mac: Ollama runs models on the CPU only there (its macOS page: "x86 (CPU only)"), so speed, not memory,
# limits the model. A 4B model whatever the memory, a 4096-token window, and no idle fact-finding by the model: that
# second kind of request would make Ollama throw away what it has read of the conversation, and the next reply would
# start by reading everything again. The choice of gemma3:4b and 4096 is a reasoned default, not a measured one:
# no model's speed has been measured on an Intel Mac yet (README.md, "Measured" says what has been and where).
INTEL = Tier("Intel", "gemma3:4b", 4096, "B-lite",
             "An Intel Mac: the model runs on the CPU only, so a 4B model whatever the memory; her own voice through "
             "Genie once the studio has converted it, else the Kokoro voice (OpenAmika's voice server has no "
             "Intel-Mac build).", learn=False)


def memory_gb() -> Optional[float]:
    """Installed memory in GB (GiB), or None when it cannot be read."""
    try:
        if platform.system() == "Darwin":
            out = subprocess.run(["/usr/sbin/sysctl", "-n", "hw.memsize"], capture_output=True, text=True, timeout=5)
            return int(out.stdout.strip()) / 2**30
        return os.sysconf("SC_PHYS_PAGES") * os.sysconf("SC_PAGE_SIZE") / 2**30
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def chip() -> str:
    """"arm64" (Apple Silicon), "x86_64" (an Intel Mac or a PC), or what the system says."""
    return platform.machine() or "unknown"


def tier_for(gb: Optional[float], machine: str = "arm64") -> Tier:
    """The tier for `gb` of memory. Unknown memory is treated as the smallest Mac. Anything that is not Apple Silicon
    gets the Intel tier whatever its memory."""
    if machine not in ("arm64", "aarch64"):
        return INTEL
    if gb is None or gb < 12:
        tier = TIERS[0]
    elif gb < 20:
        tier = TIERS[1]
    elif gb < 30:
        tier = TIERS[2]
    else:
        tier = TIERS[3]
    return tier
