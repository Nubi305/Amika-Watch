"""Honest time estimates (studio brief point 4): only from steps measured on this computer in this run or an earlier one.

Before anything is measured the estimate says so, and may quote a published reference figure labelled as such.
"""
from __future__ import annotations

from typing import Optional


def fmt_duration(seconds: float) -> str:
    seconds = max(0, int(round(seconds)))
    h, rest = divmod(seconds, 3600)
    m, s = divmod(rest, 60)
    if h:
        return f"{h} h {m:02d} min"
    if m:
        return f"{m} min {s:02d} s"
    return f"{s} s"


class Estimator:
    def __init__(self, total_steps: int, reference: Optional[str] = None) -> None:
        self.total = total_steps
        self.reference = reference
        self.measured: list[float] = []
        self.done = 0

    def record(self, seconds: float) -> None:
        self.measured.append(seconds)
        self.done += 1

    def skip(self) -> None:
        """A step already done in an earlier run: it costs nothing now and tells nothing about speed."""
        self.done += 1

    def line(self) -> str:
        left = self.total - self.done
        if left <= 0:
            return "All steps done."
        if not self.measured:
            ref = f" Reference only (not measured here): {self.reference}." if self.reference else ""
            return f"{left} steps left; time not measured yet (the first step measures it).{ref}"
        per = sum(self.measured) / len(self.measured)
        n = len(self.measured)
        return (f"{left} steps left, about {fmt_duration(per * left)} "
                f"(measured: {fmt_duration(per)} per step over {n} step{'s' if n != 1 else ''} on this computer).")
