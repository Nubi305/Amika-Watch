#!/usr/bin/env python3
"""The buddies' art in the apps (docs/briefs/buddies.md step 1): ArtSource/buddies/<buddy>/<mood>.png, 512 px, made
with a free local model (FLUX.2 [klein] 4B, Apache-2.0; R-001, D-008), turned into small WebP files, one size per
bundle:

    BuddyArt/<bundle>/Buddies/<buddy>_<mood>.webp

- phone         512 px: the iPhone app (Home, Chat, onboarding, the picker) and the Mac app (the desk)
- widgets       256 px: the iPhone widgets and the Live Activity
- watch         224 px: the Watch app
- complication   96 px: the Watch complication

project.yml copies each BuddyArt/<bundle>/Buddies folder into its bundle as "Buddies". WebP decodes with ImageIO on
iOS 14, watchOS 7 and macOS 11 and later; the asset catalog takes no WebP, so they are plain resources.

The outputs are committed (a Linux container and a Mac encode WebP alike, but not byte for byte; the check below holds
them to their sources by hash instead). BuddyArt/manifest.json records each source's SHA-256 and each output's size.

    python3 art/buddies.py            convert what changed (a new mood the lead drew, a redrawn buddy)
    python3 art/buddies.py --check    exit 1 when an output is missing, stale or extra, or the set is over budget

Moods are the ones the app knows (AmikaCore Buddies.swift BuddyMood); a buddy may have any of them but must have
`neutral`, which the app falls back to for a mood the lead has not drawn yet. The whole set must stay under 6 MB as
counted in the .ipa (check_ipa.py counts it there: ipa-room is getting the .ipa under 180 MB).
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "ArtSource" / "buddies"
OUT = ROOT / "BuddyArt"

# The app's moods, in AmikaCore Buddies.swift's order (test_buddies.py holds the two lists to each other).
MOODS = ["neutral", "happy", "sleepy", "excited", "listening", "thinking", "caring", "blink", "talk"]
BUNDLES = {"phone": 512, "widgets": 256, "watch": 224, "complication": 96}
SOURCE_SIZE = 512
QUALITY = 82
# The whole set in the .ipa (check_ipa.py BUDDY_BUDGET is the same number).
BUDGET_BYTES = 6 * 1000 * 1000


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sources(root: Path = SOURCES) -> dict[str, dict[str, Path]]:
    """{buddy: {mood: png}}, sorted. Raises ValueError for a mood the app does not know or a buddy with no neutral."""
    found: dict[str, dict[str, Path]] = {}
    for folder in sorted(p for p in root.iterdir() if p.is_dir()):
        moods = {}
        for png in sorted(folder.glob("*.png")):
            if png.stem not in MOODS:
                raise ValueError(f"{png.relative_to(root)}: {png.stem!r} is not a mood the app knows ({', '.join(MOODS)})")
            moods[png.stem] = png
        if "neutral" not in moods:
            raise ValueError(f"{folder.name}: no neutral.png (every other mood falls back to it)")
        found[folder.name] = moods
    return found


def encode(png: Path, size: int) -> bytes:
    image = Image.open(png).convert("RGB")
    if image.size != (SOURCE_SIZE, SOURCE_SIZE):
        raise ValueError(f"{png}: {image.size[0]} x {image.size[1]} px, not {SOURCE_SIZE} x {SOURCE_SIZE}")
    if size != SOURCE_SIZE:
        image = image.resize((size, size), Image.LANCZOS)
    out = io.BytesIO()
    image.save(out, "WEBP", quality=QUALITY, method=6)
    return out.getvalue()


def output(out: Path, bundle: str, buddy: str, mood: str) -> Path:
    return out / bundle / "Buddies" / f"{buddy}_{mood}.webp"


def load_manifest(out: Path) -> dict:
    path = out / "manifest.json"
    return json.loads(path.read_text()) if path.exists() else {"buddies": {}}


def build(src: Path = SOURCES, out: Path = OUT) -> list[str]:
    """Converts every source whose hash changed (or whose outputs are missing); removes outputs with no source.
    Returns what it did, one line each."""
    done = []
    manifest = load_manifest(out)
    kept = manifest.get("buddies", {})
    fresh: dict[str, dict[str, dict]] = {}
    for buddy, moods in sources(src).items():
        fresh[buddy] = {}
        for mood, png in moods.items():
            digest = sha256(png)
            old = kept.get(buddy, {}).get(mood)
            paths = {b: output(out, b, buddy, mood) for b in BUNDLES}
            if old and old.get("source_sha256") == digest and all(p.exists() for p in paths.values()):
                fresh[buddy][mood] = old
                continue
            sizes = {}
            for bundle, px in BUNDLES.items():
                data = encode(png, px)
                paths[bundle].parent.mkdir(parents=True, exist_ok=True)
                paths[bundle].write_bytes(data)
                sizes[bundle] = len(data)
            fresh[buddy][mood] = {"source_sha256": digest, "bytes": sizes}
            done.append(f"converted {buddy}/{mood}")
    for path in sorted(out.glob("*/Buddies/*.webp")):
        buddy, _, mood = path.stem.rpartition("_")
        if mood not in fresh.get(buddy, {}):
            path.unlink()
            done.append(f"removed {path.relative_to(out)}")
    manifest = {"sizes_px": BUNDLES, "quality": QUALITY, "buddies": fresh}
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
    return done


def total_bytes(out: Path = OUT) -> int:
    return sum(p.stat().st_size for p in out.glob("*/Buddies/*.webp"))


def projected_bytes(manifest: dict) -> int:
    """The set's size once every buddy has every mood: each missing mood costed as that buddy's largest drawn one."""
    total = 0
    for moods in manifest.get("buddies", {}).values():
        per = [sum(m["bytes"].values()) for m in moods.values()]
        total += sum(per) + (len(MOODS) - len(per)) * max(per, default=0)
    return total


def check(src: Path = SOURCES, out: Path = OUT) -> list[str]:
    """Problems, one line each: empty when the outputs are the sources' and within the budget."""
    problems = []
    try:
        found = sources(src)
    except ValueError as error:
        return [str(error)]
    manifest = load_manifest(out)
    kept = manifest.get("buddies", {})
    if manifest.get("sizes_px") != BUNDLES or manifest.get("quality") != QUALITY:
        problems.append("BuddyArt/manifest.json was made with other sizes or quality: run python3 art/buddies.py")
    for buddy, moods in found.items():
        for mood, png in moods.items():
            entry = kept.get(buddy, {}).get(mood)
            if not entry or entry.get("source_sha256") != sha256(png):
                problems.append(f"{buddy}/{mood}: not converted since its source changed: run python3 art/buddies.py")
                continue
            for bundle in BUNDLES:
                path = output(out, bundle, buddy, mood)
                if not path.exists():
                    problems.append(f"{path.relative_to(out)} is missing: run python3 art/buddies.py")
                elif path.stat().st_size != entry["bytes"][bundle]:
                    problems.append(f"{path.relative_to(out)} is not the file the manifest records")
    for buddy, moods in kept.items():
        for mood in moods:
            if mood not in found.get(buddy, {}):
                problems.append(f"{buddy}/{mood}: in the manifest with no source")
    for path in sorted(out.glob("*/Buddies/*")):
        buddy, _, mood = path.stem.rpartition("_")
        if path.suffix != ".webp" or mood not in found.get(buddy, {}):
            problems.append(f"{path.relative_to(out)}: no source for it")
    total = total_bytes(out)
    if total > BUDGET_BYTES:
        problems.append(f"the buddies' art is {total / 1e6:.2f} MB, over the {BUDGET_BYTES / 1e6:.0f} MB budget")
    return problems


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--check", action="store_true", help="change nothing; exit 1 on any problem")
    args = parser.parse_args(argv)
    if not args.check:
        for line in build():
            print(line)
    problems = check()
    manifest = load_manifest(OUT)
    print(f"buddies' art: {total_bytes() / 1e6:.2f} MB now; {projected_bytes(manifest) / 1e6:.2f} MB projected with "
          f"every mood drawn (budget {BUDGET_BYTES / 1e6:.0f} MB)")
    for problem in problems:
        print(f"PROBLEM  {problem}", file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
