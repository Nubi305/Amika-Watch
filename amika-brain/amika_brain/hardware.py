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
    ear: str = "small.en"  # the faster-whisper model that hears him
    own_voice_live: bool = True  # with `voice: auto`, may live replies use her own voice through Genie? (D-69)
    keep_alive: str = "30m"  # how long Ollama keeps her model loaded after a reply ("-1": as long as Ollama runs)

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
# limits the model. Measured on GitHub's Intel macOS runner (README.md, "Measured": an i7-8700B with 4 logical CPUs,
# which is not the user's Mac): gemma3:4b writes 8.7 tokens a second and finishes a short reply in about 8 s once it
# has read her persona; qwen3:8b needs 34 s; gemma3:1b 6 s but loses her character. So a 4B model whatever the
# memory, and a 4096-token window. No idle fact-finding by the model: each such call kept all the CPU's cores busy
# for 7 s there. Live replies in Kokoro, not her own voice through Genie (decision D-69; the studio's run 46971494324
# on the same kind of runner: Genie 1.5 to 3.8 times slower than speech, Kokoro 0.74). The smaller ear: base.en heard the test clip in 0.8 s where small.en took 2.5 s, both word for word.
INTEL = Tier("Intel", "gemma3:4b", 4096, "B-lite",
             "An Intel Mac: the model runs on the CPU only, so a 4B model whatever the memory; live replies in the "
             "Kokoro voice (her own voice through Genie is slower than speech on this CPU; `own_voice_live` turns it "
             "on anyway; OpenAmika's voice server has no Intel-Mac build).", learn=False, ear="base.en", own_voice_live=False,
             # D-71: reading her persona after a load takes about 100 s on a 4-core Intel runner, so her model stays
             # loaded (about 2.9 GB for gemma3:4b) instead of the waking line after every quiet half hour
             keep_alive="-1")


def memory_gb() -> Optional[float]:
    """Installed memory in GB (GiB), or None when it cannot be read."""
    try:
        if platform.system() == "Darwin":
            out = subprocess.run(["/usr/sbin/sysctl", "-n", "hw.memsize"], capture_output=True, text=True, timeout=5)
            return int(out.stdout.strip()) / 2**30
        return os.sysconf("SC_PHYS_PAGES") * os.sysconf("SC_PAGE_SIZE") / 2**30
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def physical_cores() -> Optional[int]:
    """Physical cores (not hyper-threads): `sysctl -n hw.physicalcpu` on a Mac, distinct (package, core) pairs in
    /proc/cpuinfo on Linux. None when it cannot be read."""
    try:
        if platform.system() == "Darwin":
            out = subprocess.run(["/usr/sbin/sysctl", "-n", "hw.physicalcpu"], capture_output=True, text=True, timeout=5)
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
