#!/usr/bin/env python3
"""crash-storm (docs/briefs/crash-storm.md): puts a small real GGUF where her downloaded mind goes, in an installed
simulator app's data container, so the app's own launch check finds her mind downloaded and checked. Nothing in the
app is switched: the app runs the path a TestFlight install runs once her mind has come.

The app reads her mind as ready (AmikaCore ModelFetcher.isReady) when Application Support/PhoneModels/<local> has the
manifest's byte count and <local>.fetch.json records that file's SHA-256 as checked. Her mind's file in the manifest is
2.5 GB; the small model's bytes are written first and the rest is a hole (a sparse file: no disk is used). llama.cpp
reads tensors by their offsets in the header, so the bytes after the small model's last tensor are never read.

    python3 storm_seed_mind.py --container DIR --gguf FILE [--manifest PhoneModels/phone_models.json]
    python3 storm_seed_mind.py --container DIR --remove [--manifest ...]   (the product bar's download journey: the
        card asks as on a fresh install; removes the model, its record and any partial download beside it)

Prints one STORM-SEED line: sizes only, never a path of the runner.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MIND_ID = "mind"


def mind_file(manifest: dict) -> dict:
    """The manifest's mind entry's first file: local, sha256, size."""
    models = manifest.get("models", manifest if isinstance(manifest, list) else [])
    for entry in models:
        if entry.get("id") == MIND_ID and entry.get("files"):
            return entry["files"][0]
    raise ValueError("no mind entry with a file in the manifest")


def seed(container: Path, gguf: bytes, file: dict) -> Path:
    """Writes the padded model and its checked record. Returns the model's path."""
    size = int(file["size"])
    if len(gguf) > size:
        raise ValueError(f"the small model ({len(gguf)} bytes) is larger than her mind's file ({size} bytes)")
    target = container / "Library" / "Application Support" / "PhoneModels" / file["local"]
    target.parent.mkdir(parents=True, exist_ok=True)
    with open(target, "wb") as out:
        out.write(gguf)
        out.truncate(size)  # a hole: the rest reads as zeros and takes no disk
    record = {"sha256": file["sha256"], "checksumFailures": 0, "verified": True}
    Path(str(target) + ".fetch.json").write_text(json.dumps(record))
    return target


def remove(container: Path, file: dict) -> int:
    """Removes her mind's file and everything named after it beside it (record, partial, resume data). Returns the count."""
    target = container / "Library" / "Application Support" / "PhoneModels" / file["local"]
    gone = 0
    if target.parent.is_dir():
        for path in target.parent.iterdir():
            if path.name == target.name or path.name.startswith(target.name + "."):
                path.unlink()
                gone += 1
    return gone


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--container", required=True, type=Path)
    parser.add_argument("--gguf", type=Path)
    parser.add_argument("--remove", action="store_true")
    parser.add_argument("--manifest", type=Path, default=ROOT / "PhoneModels" / "phone_models.json")
    args = parser.parse_args(argv)
    file = mind_file(json.loads(args.manifest.read_text()))
    if args.remove:
        print(f"STORM-SEED mind removed: {remove(args.container, file)} file(s)")
        return 0
    if args.gguf is None:
        parser.error("--gguf is needed unless --remove")
    data = args.gguf.read_bytes()
    if data[:4] != b"GGUF":
        print("STORM-SEED failed: the small model is not a GGUF file")
        return 1
    target = seed(args.container, data, file)
    print(f"STORM-SEED mind placed: {len(data)} model bytes, file {target.stat().st_size} bytes, record checked")
    return 0


if __name__ == "__main__":
    sys.exit(main())
