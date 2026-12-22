#!/usr/bin/env python3
"""release-gate (docs/briefs/release-gate.md, step 2): puts the made-up test pack (art/proofpack.py, D-009: a green
block nobody could take for her) where an imported art pack lives, for the app and each of its extensions in one
simulator, or takes it away again. The Release app has no switch for this, so the files are laid down as
ArtPackStore.commit leaves them: <root>/current/<target>/<file> and <root>/current/pack.json with source "import"
("From a file" in Settings).

    python3 storm_seed_pack.py --device DEVICE_DATA_DIR --prefix BUNDLE_ID [--remove]

DEVICE_DATA_DIR is ~/Library/Developer/CoreSimulator/Devices/<udid>/data. Each container there names its owner in
.com.apple.mobile_container_manager.metadata.plist: the app (BUNDLE_ID), its extensions (BUNDLE_ID.*) and its App
Groups (group.*BUNDLE_ID*). Without the App Group (a simulator build is not signed) every extension reads its own
container, so each gets the pack: what is checked is how a surface draws a pack it can read, not that it can reach it.

Adds a whole-body target, phone-full, to proofpack's: Home's figure and the floating window draw only that one.
Prints one STORM-PACK line: kinds and counts, never an identifier or a path.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import plistlib
import shutil
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "art"))
import proofpack  # noqa: E402

METADATA = ".com.apple.mobile_container_manager.metadata.plist"
KINDS = ("Application", "PluginKitPlugin")
PACK = Path("Library") / "Application Support" / "ArtPack"
SCALE = 4  # art/alive.py FULL_TARGETS: phone-full is 1080 px wide; drawn on a 270 x 750 grid
FULL = {"width": 270 * SCALE, "height": 750 * SCALE, "head_top_y": 20 * SCALE, "waist_y": 330 * SCALE, "feet_y": 735 * SCALE}


def full_body(folder: Path) -> None:
    """A green stand-in figure on a tall canvas: head, body, legs, in proofpack's colours."""
    folder.mkdir(parents=True, exist_ok=True)
    canvas = proofpack.Canvas(FULL["width"], FULL["height"])
    def block(box: tuple[int, int, int, int], colour: proofpack.RGB) -> None:
        canvas.rect(*(v * SCALE for v in box), colour)

    head = (80, 20, 190, 150)
    for box in (head, (120, 150, 150, 170), (65, 170, 205, 430), (80, 430, 125, 735), (145, 430, 190, 735)):
        block(box, proofpack.HEAD)
    for x in (100, 145):
        block((x, 70, x + 25, 90), proofpack.EYES["open"])
    block((115, 115, 155, 122), proofpack.MOUTHS["closed"])
    def patch(name: str, box: tuple[int, int, int, int], shapes: list[tuple[int, int, int, int]], colour: proofpack.RGB) -> dict:
        """A layer state as its own image: the head's colour with the state's shapes (grid units, inside `box`)."""
        x0, y0, x1, y1 = box
        image = proofpack.Canvas((x1 - x0) * SCALE, (y1 - y0) * SCALE, proofpack.HEAD)
        for sx0, sy0, sx1, sy1 in shapes:
            image.rect((sx0 - x0) * SCALE, (sy0 - y0) * SCALE, (sx1 - x0) * SCALE, (sy1 - y0) * SCALE, colour)
        (folder / name).write_bytes(image.png())
        return {"file": name, "x": x0 * SCALE, "y": y0 * SCALE, "width": image.width, "height": image.height}

    eyes_closed = patch("eyes_closed.png", (95, 65, 175, 95), [(100, 78, 125, 84), (145, 78, 170, 84)], proofpack.EYES["closed"])
    mouth_a = patch("mouth_a.png", (110, 105, 160, 135), [(118, 108, 152, 132)], proofpack.MOUTHS["a"])
    manifest = {
        "schema": proofpack.SCHEMA, "target": "phone-full", "method": "layers",
        "canvas": {"width": FULL["width"], "height": FULL["height"]}, "base": "base.png",
        "pivot": {"x": 0.5, "y": round(FULL["feet_y"] / FULL["height"], 4)},
        "full_body": {k: FULL[k] for k in ("head_top_y", "waist_y", "feet_y")},
        "layers": {"eyes": {"default": "open", "states": {"open": {"file": None}, "closed": eyes_closed}},
                   "mouth": {"default": "closed", "states": {"closed": {"file": None}, "a": mouth_a}}},
        "emotions": {name: {"eyes": "open", "mouth": "closed"} for name in proofpack.EMOTIONS},
        "regions": {"face": {"x": head[0] * SCALE, "y": head[1] * SCALE, "width": (head[2] - head[0]) * SCALE,
                             "height": (head[3] - head[1]) * SCALE}},
        "credits": ["Made-up test art (storm_seed_pack.py). Not Amika."],
    }
    (folder / "base.png").write_bytes(canvas.png())
    (folder / "manifest.json").write_text(json.dumps(manifest))


def build(out: Path) -> Path:
    """OUT/current as the store keeps it. Returns it."""
    proofpack.write_pack(out)
    current = out / "layers"
    full_body(current / "phone-full")
    targets = {}
    for folder in sorted(p for p in current.iterdir() if p.is_dir()):
        files = [{"name": f.name, "sha256": hashlib.sha256(f.read_bytes()).hexdigest(), "bytes": f.stat().st_size}
                 for f in sorted(folder.iterdir())]
        targets[folder.name] = {"method": "layers", "files": files}
    (current / "pack.json").write_text(json.dumps({"version": "storm-test-pack", "targets": targets, "source": "import"}))
    return current


def containers(device: Path, prefix: str) -> dict[str, list[Path]]:
    """The app's, its extensions' and its groups' data containers in this simulator."""
    found: dict[str, list[Path]] = {"app": [], "extension": [], "group": []}
    for kind in KINDS + ("Shared/AppGroup",):
        base = device / "Containers" / (kind if kind.startswith("Shared") else f"Data/{kind}")
        for folder in sorted(base.iterdir()) if base.is_dir() else []:
            try:
                owner = plistlib.loads((folder / METADATA).read_bytes()).get("MCMMetadataIdentifier", "")
            except (OSError, ValueError, plistlib.InvalidFileException):
                continue
            if owner == prefix:
                found["app"].append(folder)
            elif owner.startswith(prefix + "."):
                found["extension"].append(folder)
            elif owner.startswith("group.") and prefix in owner:
                found["group"].append(folder)
    return found


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--device", required=True, type=Path)
    ap.add_argument("--prefix", required=True)
    ap.add_argument("--remove", action="store_true")
    a = ap.parse_args(argv)
    found = containers(a.device, a.prefix)
    if not found["app"]:
        print("STORM-PACK failed: the app has no data container in this simulator")
        return 1
    with tempfile.TemporaryDirectory() as tmp:
        current = None if a.remove else build(Path(tmp))
        for folder in (f for group in found.values() for f in group):
            root = folder / PACK
            shutil.rmtree(root, ignore_errors=True)
            if current:
                shutil.copytree(current, root / "current")
    print(f"STORM-PACK {'removed' if a.remove else 'placed'} "
          + " ".join(f"{kind}={len(folders)}" for kind, folders in found.items()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
