"""Checks before a job starts: the GPU (nvidia-smi) and its free VRAM, or an Apple Silicon Mac and its memory (sysctl),
and free disk space (studio brief point 4; the user's computer is an Intel Mac, D-61).

A job states what it needs (`Needs`); `check` returns a report and raises StudioError listing every problem, so the
user fixes them in one pass. Everything external (nvidia-smi, disk usage) is injectable for the tests.
"""
from __future__ import annotations

import platform
import shutil
import subprocess
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable, Optional, Sequence

from .common import StudioError

GIB = 1024 ** 3

Runner = Callable[[Sequence[str]], str]
DiskFree = Callable[[Path], int]


@dataclass(frozen=True)
class Gpu:
    name: str
    total_mib: int
    free_mib: int
    driver: str


@dataclass(frozen=True)
class Mac:
    """An Apple Silicon Mac: its GPU shares the computer's memory, so the whole memory is the figure that matters."""
    chip: str
    memory_gib: float
    apple_silicon: bool = True  # False: an Intel Mac (x86_64), where neither MLX nor current PyTorch runs


@dataclass(frozen=True)
class Needs:
    """What a job needs. `vram_gib` 0 = no GPU needed. `mac_memory_gib` > 0 = the job can also run on an Apple Silicon
    Mac with that much memory (0 = it cannot run on a Mac). `disk` = bytes per folder (summed when folders share a
    disk)."""
    job: str
    vram_gib: float = 0.0
    disk: dict[Path, int] = field(default_factory=dict)
    mac_memory_gib: float = 0.0


@dataclass
class Report:
    gpus: list[Gpu]
    disk_free: dict[Path, int]
    problems: list[str]
    notes: list[str]
    mac: Optional[Mac] = None

    def lines(self) -> list[str]:
        out = []
        if self.mac:
            out.append(f"Mac: {self.mac.chip}, {self.mac.memory_gib:.0f} GiB memory "
                       + ("(shared with its GPU)" if self.mac.apple_silicon else "(an Intel Mac)"))
        elif self.gpus:
            for g in self.gpus:
                out.append(f"GPU: {g.name}, {g.free_mib / 1024:.1f} of {g.total_mib / 1024:.1f} GiB free, driver {g.driver}")
        else:
            out.append("GPU: none found (nvidia-smi)")
        for path, free in self.disk_free.items():
            out.append(f"Disk: {free / GIB:.1f} GiB free at {path}")
        return out + self.notes


def run_command(argv: Sequence[str]) -> str:
    return subprocess.run(list(argv), check=True, capture_output=True, text=True, timeout=30).stdout


def disk_free(path: Path) -> int:
    p = Path(path)
    while not p.exists() and p != p.parent:
        p = p.parent
    return shutil.disk_usage(p).free


def query_gpus(run: Runner = run_command) -> list[Gpu]:
    """NVIDIA GPUs from nvidia-smi; [] when it is missing or fails (no NVIDIA driver)."""
    try:
        text = run(["nvidia-smi", "--query-gpu=name,memory.total,memory.free,driver_version",
                    "--format=csv,noheader,nounits"])
    except (OSError, subprocess.SubprocessError):
        return []
    gpus = []
    for line in text.splitlines():
        parts = [p.strip() for p in line.split(",")]
        if len(parts) < 4:
            continue
        try:
            gpus.append(Gpu(parts[0], int(float(parts[1])), int(float(parts[2])), parts[3]))
        except ValueError:
            continue
    return gpus


def query_mac(run: Runner = run_command, system: Optional[tuple[str, str]] = None) -> Optional[Mac]:
    """This computer if it is a Mac, else None: Apple Silicon (macOS on arm64) or Intel. Memory and chip name from
    sysctl."""
    name, machine = system or (platform.system(), platform.machine())
    if name != "Darwin":
        return None
    try:
        memory = int(run(["sysctl", "-n", "hw.memsize"]).strip()) / GIB
    except (OSError, subprocess.SubprocessError, ValueError):
        memory = 0.0
    try:
        chip = run(["sysctl", "-n", "machdep.cpu.brand_string"]).strip() or "Mac"
    except (OSError, subprocess.SubprocessError):
        chip = "Mac"
    return Mac(chip, memory, machine == "arm64")


def accelerator(run: Runner = run_command, system: Optional[tuple[str, str]] = None) -> str:
    """What this computer can generate video with: "nvidia", "apple" or "none"."""
    if query_gpus(run):
        return "nvidia"
    mac = query_mac(run, system)
    return "apple" if mac is not None and mac.apple_silicon else "none"


def _same_disk_groups(paths: dict[Path, int], free_of: DiskFree) -> list[tuple[list[Path], int, int]]:
    """Folders on the same disk share its free space: group them by the free bytes reported and their anchor."""
    groups: dict[tuple[str, int], tuple[list[Path], int]] = {}
    for path, need in paths.items():
        free = free_of(path)
        anchor = Path(path).resolve().anchor
        key = (anchor, free)
        listed, total = groups.get(key, ([], 0))
        groups[key] = (listed + [path], total + need)
    return [(listed, need, free) for (anchor, free), (listed, need) in groups.items()]


def check(needs: Needs, *, run: Runner = run_command, free_of: DiskFree = disk_free, dry_run: bool = False,
          force_vram: bool = False, system: Optional[tuple[str, str]] = None) -> Report:
    gpus = query_gpus(run)
    mac = None if gpus else query_mac(run, system)
    problems: list[str] = []
    notes: list[str] = []
    if needs.vram_gib > 0:
        best: Optional[Gpu] = max(gpus, key=lambda g: g.free_mib, default=None)
        if best is None and mac is not None and not mac.apple_silicon:
            msg = (f"{needs.job} cannot run on this Mac: it is an Intel Mac ({mac.chip}, {mac.memory_gib:.0f} GiB). "
                   f"{needs.job} needs a PC with an NVIDIA GPU ({needs.vram_gib:g} GiB free)"
                   + (f" or an Apple Silicon Mac with {needs.mac_memory_gib:g} GiB of memory" if needs.mac_memory_gib else "")
                   + ". Nothing else is missing: without the motion library Amika uses her layered stills.")
            (notes if dry_run else problems).append(("dry run: " if dry_run else "") + msg)
        elif best is None and mac is not None and needs.mac_memory_gib > 0:
            if mac.memory_gib < needs.mac_memory_gib:
                msg = (f"{needs.job} needs an Apple Silicon Mac with {needs.mac_memory_gib:g} GiB of memory (the size "
                       f"published runs used; not measured by this project); this Mac has {mac.memory_gib:.0f} GiB. "
                       "Nothing else is missing: without the motion library Amika uses her layered stills. "
                       "--force-memory tries anyway (it may be very slow or run out of memory).")
                if dry_run or force_vram:
                    notes.append(("dry run: " if dry_run else "--force-memory: ") + msg)
                else:
                    problems.append(msg)
        elif best is None and mac is not None:
            msg = (f"{needs.job} needs an NVIDIA GPU with {needs.vram_gib:g} GiB free, which a Mac does not have.")
            (notes if dry_run else problems).append(("dry run: " if dry_run else "") + msg)
        elif best is None:
            msg = (f"{needs.job} needs an NVIDIA GPU with {needs.vram_gib:g} GiB free; nvidia-smi found none. "
                   "Install the NVIDIA driver, or run it on an Apple Silicon Mac (docs/STUDIO.md).")
            (notes if dry_run else problems).append(("dry run: " if dry_run else "") + msg)
        elif best.free_mib / 1024 < needs.vram_gib:
            msg = (f"{needs.job} needs {needs.vram_gib:g} GiB of free VRAM; {best.name} has "
                   f"{best.free_mib / 1024:.1f} GiB free. Close OpenAmika (its LLM and voice use the GPU) and other GPU "
                   "programs, then run again.")
            if dry_run or force_vram:
                notes.append(("dry run: " if dry_run else "--force-vram: ") + msg)
            else:
                problems.append(msg)
    free_map = {}
    for listed, need, free in _same_disk_groups(needs.disk, free_of):
        for p in listed:
            free_map[p] = free
        if need > free:
            where = ", ".join(str(p) for p in listed)
            problems.append(f"{needs.job} needs {need / GIB:.1f} GiB free at {where}; {free / GIB:.1f} GiB is free.")
    report = Report(gpus, free_map, problems, notes, mac)
    if problems:
        raise StudioError("Cannot start:\n- " + "\n- ".join(problems))
    return report
