"""Resume after an interruption (studio brief point 4).

Each job keeps `<out>/<job>/state.json`: the steps it finished, each with the files it wrote and their SHA-256. A
rerun skips a step only when every one of its files is still there with the same hash; anything else is done again.
Files are written as `.part` and renamed, so an interrupted write never looks finished. The step's settings
(`key`) are stored too: changing them (another seed, another model) redoes the step.
"""
from __future__ import annotations

import time
from pathlib import Path
from typing import Any, Optional

from .common import atomic_write_json, read_json, sha256_file

STATE_VERSION = 1


class JobState:
    def __init__(self, folder: Path, job: str) -> None:
        self.folder = Path(folder)
        self.path = self.folder / "state.json"
        self.job = job
        self.steps: dict[str, dict[str, Any]] = {}
        if self.path.is_file():
            try:
                data = read_json(self.path)
                if data.get("version") == STATE_VERSION and data.get("job") == job:
                    self.steps = dict(data.get("steps") or {})
            except (OSError, ValueError):
                self.steps = {}  # a damaged state file: start over rather than trust it

    def done(self, step: str, key: Any = None) -> Optional[dict[str, Any]]:
        """The step's record if it finished with the same key and its files are intact, else None."""
        rec = self.steps.get(step)
        if not rec or rec.get("key") != key:
            return None
        for name, digest in (rec.get("files") or {}).items():
            f = self.folder / name
            if not f.is_file() or sha256_file(f) != digest:
                return None
        return rec

    def finish(self, step: str, files: list[Path], key: Any = None, **info: Any) -> dict[str, Any]:
        rec = {"key": key, "finished_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
               "files": {str(Path(f).relative_to(self.folder).as_posix()): sha256_file(Path(f)) for f in files}, **info}
        self.steps[step] = rec
        self.save()
        return rec

    def forget(self, step: str) -> None:
        if self.steps.pop(step, None) is not None:
            self.save()

    def save(self) -> None:
        atomic_write_json(self.path, {"version": STATE_VERSION, "job": self.job, "steps": self.steps})
