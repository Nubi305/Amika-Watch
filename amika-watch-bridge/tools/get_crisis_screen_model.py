"""Download the crisis screen's base model (bridge/crisis_model.py, docs/CRISIS.md "The screen") at its pinned
revision and check every file's size and SHA-256.

    python tools/get_crisis_screen_model.py                # into MODEL_DIR (default ./models)/crisis-screen/<revision>
    python tools/get_crisis_screen_model.py --dir DIR      # into DIR/crisis-screen/<revision>
    python tools/get_crisis_screen_model.py --verify       # only check what is there

The pin is crisis_model.BASE_PIN: BAAI/bge-small-en-v1.5 (MIT), three files, about 134 MB. A file that does not
match is deleted and the script exits 1; the Bridge never loads one unverified (it checks again at load). The
adapter (bridge/crisis_screen_adapter.npz) is in git, pinned by crisis_model.ADAPTER_SHA256. Hugging Face is free
and needs no account for this public repo (R-001). Once the files are there the Bridge needs no network for them.
"""
from __future__ import annotations

import argparse
import os
import sys
import urllib.request
from pathlib import Path
from typing import Callable, Optional

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
from bridge import crisis_model  # noqa: E402

PIN = crisis_model.BASE_PIN


def url(name: str) -> str:
    return f"https://huggingface.co/{PIN['repo']}/resolve/{PIN['revision']}/{name}"


def problem(path: Path, name: str) -> Optional[str]:
    """None when the file is the pinned one, else what is wrong."""
    pin = PIN["files"][name]
    if not path.is_file():
        return f"{name}: not there"
    if path.stat().st_size != pin["size"]:
        return f"{name}: size {path.stat().st_size} != pinned {pin['size']}"
    actual = crisis_model.sha256_of(path)
    if actual != pin["sha256"]:
        return f"{name}: sha256 {actual} != pinned {pin['sha256']}"
    return None


def urllib_fetch(source: str, target: Path) -> None:
    with urllib.request.urlopen(source, timeout=60) as response, target.open("wb") as out:  # noqa: S310 (https, pinned)
        while block := response.read(1 << 20):
            out.write(block)


def fetch_all(folder: Path, fetch: Callable[[str, Path], None] = urllib_fetch) -> list[str]:
    """Downloads each file that is not already the pinned one. Returns the problems left (empty: all good)."""
    folder.mkdir(parents=True, exist_ok=True)
    problems = []
    for name in PIN["files"]:
        path = folder / name
        if problem(path, name) is None:
            continue
        partial = path.with_name(path.name + ".part")
        try:
            fetch(url(name), partial)
        except Exception as exc:  # network: reported, nothing half-written is kept
            partial.unlink(missing_ok=True)
            problems.append(f"{name}: download failed ({type(exc).__name__})")
            continue
        partial.replace(path)
        wrong = problem(path, name)
        if wrong is not None:
            path.unlink(missing_ok=True)
            problems.append(wrong)
    return problems


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dir", type=Path, default=None, help="the models folder (default: MODEL_DIR or ./models)")
    parser.add_argument("--verify", action="store_true")
    args = parser.parse_args(argv)
    root = args.dir or (Path(os.environ["MODEL_DIR"]).expanduser() if os.environ.get("MODEL_DIR", "").strip() else None)
    folder = crisis_model.base_dir(root)
    if args.verify:
        problems = [p for name in PIN["files"] if (p := problem(folder / name, name))]
    else:
        problems = fetch_all(folder)
    for p in problems:
        print(f"crisis screen: {p}", file=sys.stderr)
    if problems:
        return 1
    print(f"crisis screen model: {folder} ({PIN['repo']}@{PIN['revision'][:12]}, licence {PIN['license']}), verified")
    return 0


if __name__ == "__main__":
    sys.exit(main())
