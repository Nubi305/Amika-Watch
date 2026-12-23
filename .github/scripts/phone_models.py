#!/usr/bin/env python3
"""The iPhone's model files, in one manifest: PhoneModels/phone_models.json (docs/briefs/phone-ship.md item 1).

Each model has a name, version, licence, how it reaches the iPhone (bundled in the .ipa, or downloaded by the app:
her mind and, since ipa-room, her Kokoro voice)
and its files, each with URL, SHA-256 and size. The voice and VAD files are the Bridge's own pins
(amika-watch-bridge/bridge/model_manifest.json): this script writes them from it and `check` fails when the two
disagree. Her mind (phone-bakeoff picks it) is filled in with `set-file`. The crisis screen is built in CI, not
downloaded (crisis-reach: tools/export_crisis_screen.py on pinned inputs; .github/scripts/build_crisis_screen.sh): its
entry has no URL, only `built_by`, and its name, size and SHA-256 are AmikaCore CrisisScreenModel's constants, which
`check` compares.

    python3 .github/scripts/phone_models.py write               regenerate the manifest from the Bridge's
    python3 .github/scripts/phone_models.py check               exit 1 on any problem (CI and check_all run it)
    python3 .github/scripts/phone_models.py fetch DIR           download every bundled file into DIR, SHA-256 checked
                                                                (the built screen must be there; --without-built skips it);
                                                                first removes any file in DIR that is not a bundled one
    python3 .github/scripts/phone_models.py table [IPA]         the per-asset table (Markdown); with an .ipa, measured
    python3 .github/scripts/phone_models.py set-file MODEL --url U --sha256 H --size N --licence L [--licence-url U]

Standard library only. Hugging Face is the one public host allowed for model weights (decision recorded for the
lead; the app's FluidAudio registry stays pointed at models.invalid, so nothing else reaches it).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "PhoneModels" / "phone_models.json"
BRIDGE = ROOT / "amika-watch-bridge" / "bridge" / "model_manifest.json"
ALLOWED_HOSTS = ["huggingface.co"]
SCREEN_SWIFT = ROOT / "AmikaCore" / "Sources" / "AmikaCore" / "CrisisScreenModel.swift"
SCREEN_BUILDER = "amika-watch-bridge/tools/export_crisis_screen.py"
SCREEN_BASE = "https://huggingface.co/BAAI/bge-small-en-v1.5/tree/5c38ec7c405ec4b44b94cc5a9bb96e735b38267a"
# The meaning factors (phone-meaning, docs/MEANING.md): the crisis adapter's low-rank factors, which take the adapter off
# the screen's file again so MeaningEncoder reads the base encoder. Built in CI from the adapter in git, never downloaded;
# their name, size and SHA-256 are AmikaCore MeaningEncoder's constants.
MEANING_SWIFT = ROOT / "AmikaCore" / "Sources" / "AmikaCore" / "MeaningEncoder.swift"
MEANING_BUILDER = "amika-watch-bridge/tools/export_meaning_factors.py"
# The .ipa's ceiling (App Store asks before a cellular download above it; docs/PHONE_FIRST.md B11).
IPA_LIMIT_BYTES = 200 * 1000 * 1000
HEX64 = re.compile(r"^[0-9a-f]{64}$")
KOKORO_LICENCE = "https://huggingface.co/FluidInference/kokoro-82m-coreml/blob/2a6fab11d9a58509115c37b56a82a1b3357893b9/README.md"
SILERO_LICENCE = "https://huggingface.co/FluidInference/silero-vad-coreml"

# What the Bridge's manifest does not say: names, licences, delivery. Groups are the Bridge's (LiteModelGroup).
# Her Kokoro voice is downloaded, not bundled (ipa-room, the lead's ruling): it took the .ipa over the 200 MB bar, and
# she speaks only with an on-device mind, which downloads after install anyway, so her voice comes with it (or on its
# own when the Mac is her brain). The VAD, the crisis screen and the meaning factors stay bundled: crisis screening
# works the moment the app is installed, with nothing downloaded (R-022).
MODELS = [
    {"id": "kokoro_ane", "name": "Kokoro 82M voice (Core ML, Neural Engine)", "role": "voice",
     "licence": "Apache-2.0", "licence_url": KOKORO_LICENCE, "delivery": "downloaded", "bridge_group": "kokoro_ane"},
    {"id": "kokoro_g2p", "name": "Kokoro G2P (letters to phonemes)", "role": "voice",
     "licence": "Apache-2.0", "licence_url": KOKORO_LICENCE, "delivery": "downloaded", "bridge_group": "kokoro_g2p"},
    {"id": "kokoro_lexicon", "name": "Kokoro US English lexicon", "role": "voice",
     "licence": "Apache-2.0", "licence_url": KOKORO_LICENCE, "delivery": "downloaded", "bridge_group": "kokoro_lexicon"},
    {"id": "silero_vad", "name": "Silero VAD v6.2.1 (Core ML)", "role": "vad",
     "licence": "MIT", "licence_url": SILERO_LICENCE, "delivery": "bundled", "bridge_group": "silero_vad"},
]
# Filled by their owners with `set-file`; kept as they are by `write`.
PENDING = [
    {"id": "mind", "name": "Her mind (GGUF; phone-bakeoff picks the file)", "role": "mind", "licence": "",
     "licence_url": "", "delivery": "downloaded", "owner": "phone-bakeoff", "pending": True,
     "files": [{"local": "mind/model.gguf", "url": "", "sha256": "", "size": 0}]},
    # mind-up (docs/MIND_UP.md): the new mind offered beside her current one, chosen in Settings (AmikaCore
    # HerMindChoice; the default stays the current one). Its own file, so choosing back needs no download.
    {"id": "mind_new", "name": "Her new mind (GGUF; mind-up picks the file)", "role": "mind", "licence": "",
     "licence_url": "", "delivery": "downloaded", "owner": "mind-up", "pending": True,
     "files": [{"local": "mind-new/model.gguf", "url": "", "sha256": "", "size": 0}]},
    # voice-turns: Smart Turn v3.2 (BSD-2-Clause), the end-of-turn judge (AmikaCore TurnEnd). Hugging Face has it as
    # ONNX only (pipecat-ai/smart-turn-v3@f766f81d, smart-turn-v3.2-cpu.onnx, 8,679,182 bytes); the app runs Core ML,
    # so its file is filled in with `set-file` once a Core ML build is on Hugging Face. Until then the iPhone ends a
    # turn after 1.5 s of quiet, as before.
    {"id": "smart_turn", "name": "Smart Turn v3.2 (end of turn; Core ML build pending)", "role": "turn",
     "licence": "", "licence_url": "", "delivery": "downloaded", "owner": "voice-turns", "pending": True,
     "files": [{"local": "turn/smart-turn-v3.2.mlmodelc.zip", "url": "", "sha256": "", "size": 0}]},
]
# Her eyes (phone-look, docs/briefs/phone-look.md): Gemma 3 4B's vision projector, from the same ggml-org repository and
# revision as her mind. Downloaded with her mind, never bundled (the .ipa must not grow). f16 is the smallest projector
# published for this model (bf16 is the same 851 MB, f32 twice it; ggml-org, unsloth, bartowski, lmstudio-community).
GEMMA_REPO = "ggml-org/gemma-3-4b-it-GGUF"
GEMMA_REVISION = "d0976223747697cb51e056d85c532013931fe52e"
EYES = {"id": "eyes", "name": "Her eyes (Gemma 3 4B's vision projector, f16)", "role": "look",
        "licence": "Gemma Terms of Use", "licence_url": "https://ai.google.dev/gemma/terms", "delivery": "downloaded",
        "owner": "phone-look", "version": f"{GEMMA_REPO}@{GEMMA_REVISION} (mmproj-model-f16)",
        "files": [{"local": "mind/mmproj.gguf",
                   "url": f"https://huggingface.co/{GEMMA_REPO}/resolve/{GEMMA_REVISION}/mmproj-model-f16.gguf",
                   "sha256": "8c0fb064b019a6972856aaae2c7e4792858af3ca4561be2dbf649123ba6c40cb", "size": 851251104}]}
ROLES = {"voice", "vad", "mind", "look", "screen", "meaning", "turn"}


def screen_pin(source: Path | None = None) -> dict:
    """The crisis screen's file as AmikaCore pins it (CrisisScreenModel.fileName, .byteCount, .sha256)."""
    text = (source or SCREEN_SWIFT).read_text()
    name = re.search(r'static let fileName = "([^"]+)"', text).group(1)
    size = int(re.search(r"static let byteCount = ([0-9_]+)", text).group(1).replace("_", ""))
    sha = re.search(r'static let sha256 = "([0-9a-f]{64})"', text).group(1)
    return {"local": f"crisis/{name}", "built_by": SCREEN_BUILDER, "url": "", "sha256": sha, "size": size}


def screen_model(source: Path | None = None) -> dict:
    """Bundled; built in CI from BAAI/bge-small-en-v1.5 (MIT) at its pinned revision and the adapter in git (trained
    on made-up lines only), merged and written as fp16 (int8 moved P(card) by up to 0.066: crisis-reach)."""
    pin = screen_pin(source)
    return {"id": "crisis_screen", "name": "Crisis screen (BAAI/bge-small-en-v1.5 with Amika's adapter merged, fp16)",
            "role": "screen", "licence": "MIT", "licence_url": SCREEN_BASE, "delivery": "bundled",
            "owner": "crisis-reach", "version": pin["local"].split("/", 1)[1].removesuffix(".bin"), "files": [pin]}


def meaning_pin(source: Path | None = None) -> dict:
    """The meaning factors as AmikaCore pins them (MeaningEncoder.fileName, .byteCount, .sha256)."""
    text = (source or MEANING_SWIFT).read_text()
    name = re.search(r'static let fileName = "([^"]+)"', text).group(1)
    size = int(re.search(r"static let byteCount = ([0-9_]+)", text).group(1).replace("_", ""))
    sha = re.search(r'static let sha256 = "([0-9a-f]{64})"', text).group(1)
    return {"local": f"meaning/{name}", "built_by": MEANING_BUILDER, "url": "", "sha256": sha, "size": size}


def meaning_model(source: Path | None = None) -> dict:
    """Bundled; built in CI from the crisis adapter in git (our own numbers, trained on made-up lines only). With the
    screen's file it gives back BAAI/bge-small-en-v1.5 (MIT) at its pinned revision: no second model."""
    pin = meaning_pin(source)
    return {"id": "meaning_factors",
            "name": "Meaning factors (the crisis adapter's low-rank factors: with the screen's file, bge-small-en-v1.5 again)",
            "role": "meaning", "licence": "MIT", "licence_url": SCREEN_BASE, "delivery": "bundled",
            "owner": "phone-meaning", "version": pin["local"].split("/", 1)[1].removesuffix(".bin"), "files": [pin]}


DELIVERIES = {"bundled", "downloaded"}


def hf_url(repo: str, revision: str, path: str) -> str:
    return f"https://huggingface.co/{repo}/resolve/{revision}/{path}"


def build(bridge: list[dict], existing: dict | None = None) -> dict:
    """The manifest from the Bridge's pins, keeping what the owners of pending models already filled in."""
    models = []
    for meta in MODELS:
        files = [{"local": f["local"], "url": hf_url(f["repo"], f["revision"], f["path"]), "sha256": f["sha256"],
                  "size": f["size"]} for f in bridge if f["group"] == meta["bridge_group"]]
        revisions = sorted({f"{f['repo']}@{f['revision']}" for f in bridge if f["group"] == meta["bridge_group"]})
        models.append({**meta, "version": ", ".join(revisions), "files": files})
    kept = {m["id"]: m for m in (existing or {}).get("models", [])}
    for meta in PENDING:
        models.append(kept.get(meta["id"], {**meta, "version": ""}))
        if meta["id"] == "mind":
            models.append(dict(EYES, files=[dict(f) for f in EYES["files"]]))
    models.append(screen_model())
    models.append(meaning_model())
    return {"schema": 1, "allowed_hosts": ALLOWED_HOSTS, "ipa_limit_bytes": IPA_LIMIT_BYTES, "models": models}


def safe_local(local: str) -> bool:
    parts = local.split("/")
    return bool(local) and not local.startswith("/") and all(p not in ("", ".", "..") for p in parts)


def problems(manifest: dict, bridge: list[dict] | None = None) -> list[str]:
    found: list[str] = []
    hosts = set(manifest.get("allowed_hosts") or [])
    if hosts != set(ALLOWED_HOSTS):
        found.append(f"allowed_hosts is {sorted(hosts)}, expected {ALLOWED_HOSTS}")
    ids, locals_ = set(), set()
    for model in manifest.get("models", []):
        mid = model.get("id", "?")
        if mid in ids:
            found.append(f"{mid}: listed twice")
        ids.add(mid)
        if model.get("role") not in ROLES:
            found.append(f"{mid}: role {model.get('role')!r} is not one of {sorted(ROLES)}")
        if model.get("delivery") not in DELIVERIES:
            found.append(f"{mid}: delivery {model.get('delivery')!r} is not one of {sorted(DELIVERIES)}")
        pending = model.get("pending") is True
        if not pending:
            for key in ("name", "version", "licence", "licence_url"):
                if not model.get(key):
                    found.append(f"{mid}: no {key}")
            if not model.get("files"):
                found.append(f"{mid}: no files")
        for f in model.get("files", []):
            local = f.get("local", "")
            if not safe_local(local):
                found.append(f"{mid}: unsafe local path {local!r}")
            if local in locals_:
                found.append(f"{mid}: local path {local} used twice")
            locals_.add(local)
            if pending and not f.get("url"):
                continue
            if f.get("built_by"):
                # Built in CI, never downloaded by the app: no URL; its builder must be in the repo.
                if f.get("url"):
                    found.append(f"{mid}: {local}: a built file has no URL")
                if not (ROOT / f["built_by"]).is_file():
                    found.append(f"{mid}: {local}: builder {f['built_by']} is not in the repo")
                if model.get("delivery") != "bundled":
                    found.append(f"{mid}: a built file must be bundled")
            else:
                url = f.get("url", "")
                host = re.match(r"^https://([^/]+)/", url)
                if not host or host.group(1) not in hosts:
                    found.append(f"{mid}: {local}: URL {url!r} is not https on an allowed host")
            if not HEX64.match(f.get("sha256", "")):
                found.append(f"{mid}: {local}: sha256 is not 64 lowercase hex digits")
            if not isinstance(f.get("size"), int) or f["size"] <= 0:
                found.append(f"{mid}: {local}: size must be a positive integer")
    if bridge is not None:
        mine = {f["local"]: f for m in manifest.get("models", []) for f in m.get("files", [])}
        for b in bridge:
            f = mine.get(b["local"])
            if f is None:
                found.append(f"the Bridge's {b['local']} is not in the phone manifest")
            elif (f["sha256"], f["size"], f["url"]) != (b["sha256"], b["size"], hf_url(b["repo"], b["revision"], b["path"])):
                found.append(f"{b['local']}: differs from the Bridge's pin (sha256, size or revision)")
    return found


def load(path: Path | None = None) -> dict:
    return json.loads((path or MANIFEST).read_text())


def save(manifest: dict, path: Path | None = None) -> None:
    (path or MANIFEST).write_text(json.dumps(manifest, indent=1) + "\n")


def bundled_files(manifest: dict) -> list[dict]:
    return [f for m in manifest["models"] if m["delivery"] == "bundled" and not m.get("pending")
            for f in m["files"]]


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def redirect_allowed(url: str) -> bool:
    """Hugging Face answers a resolve URL with a 302 to its CDN (us.aws.cdn.hf.co): bytes may come only from https on
    hf.co or huggingface.co or a host under them (the lead's rule, as PhoneModelManifest.allowsRedirect)."""
    match = re.match(r"^https://([^/:?#]+)", url or "", re.I)
    host = match.group(1).lower() if match else ""
    return any(host == h or host.endswith("." + h) for h in ("hf.co", "huggingface.co"))


def prune(manifest: dict, dest: Path) -> list[str]:
    """Removes every file under dest that is not a bundled file of the manifest, and returns their paths (relative).
    The folder is copied into the app whole (project.yml), so a file left from an older manifest (her Kokoro voice
    before ipa-room, from a cache or a local fetch) would ship without anyone choosing it."""
    keep = {f["local"] for f in bundled_files(manifest)}
    removed = []
    if not dest.is_dir():
        return removed
    for path in sorted(dest.rglob("*")):
        if path.is_file() or path.is_symlink():
            local = path.relative_to(dest).as_posix()
            if local not in keep:
                path.unlink()
                removed.append(local)
    for path in sorted((p for p in dest.rglob("*") if p.is_dir()), key=lambda p: len(p.parts), reverse=True):
        if not any(path.iterdir()):
            path.rmdir()
    return removed


def fetch(manifest: dict, dest: Path, opener=urllib.request.urlopen, built: bool = True) -> int:
    """Downloads every bundled file into dest/<local>; a file already there with the right SHA-256 is kept. Any
    mismatch removes the file and exits 1: a wrong byte never reaches the .ipa. A built file (the crisis screen, the
    meaning factors) is never downloaded: it must already be there (build_crisis_screen.sh, build_meaning_factors.sh),
    with its pinned size and SHA-256, or this exits 1; `built=False` leaves it out (a build without the screen: the app's phrases screen alone)."""
    total = 0
    for f in bundled_files(manifest):
        target = dest / f["local"]
        if f.get("built_by") and not built:
            continue
        if target.exists() and target.stat().st_size == f["size"] and sha256_of(target) == f["sha256"]:
            total += f["size"]
            continue
        if f.get("built_by"):
            raise SystemExit(f"{f['local']}: not there or not the pinned bytes; build it first ({f['built_by']})")
        target.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as tmp:
            with opener(f["url"]) as response:
                final = response.geturl() if hasattr(response, "geturl") else f["url"]
                if not redirect_allowed(final):
                    Path(tmp.name).unlink()
                    raise SystemExit(f"{f['local']}: redirected off Hugging Face; not bundled")
                for block in iter(lambda: response.read(1 << 20), b""):
                    tmp.write(block)
        part = Path(tmp.name)
        if part.stat().st_size != f["size"] or sha256_of(part) != f["sha256"]:
            part.unlink()
            raise SystemExit(f"SHA-256 or size mismatch for {f['local']}: not bundled")
        part.replace(target)
        total += f["size"]
    return total


def table(manifest: dict, ipa: str | None = None) -> list[str]:
    """Markdown: every model file of the manifest, with its size in the .ipa when one is given (compressed / as
    stored), else 'not in this .ipa'."""
    stored: dict[str, tuple[int, int]] = {}
    if ipa:
        with zipfile.ZipFile(ipa) as archive:
            for info in archive.infolist():
                marker = "/PhoneModels/voice/"
                if marker in info.filename:
                    stored[info.filename.split(marker, 1)[1]] = (info.compress_size, info.file_size)
    lines = ["| Model | File | Delivery | Licence | Size (MB) | In the .ipa, compressed (MB) |", "|---|---|---|---|---|---|"]
    for m in manifest["models"]:
        files = m.get("files") or [{"local": "(none yet)", "size": 0}]
        for f in files:
            delivery = "pending" if m.get("pending") else m["delivery"] + (" (built in CI)" if f.get("built_by") else "")
            got = stored.get(f["local"])
            inside = f"{got[0] / 1e6:.2f}" if got else ("not in this .ipa" if ipa else "not measured")
            lines.append(f"| {m['id']} | {f['local']} | {delivery} | {m.get('licence') or 'pending'} | "
                         f"{f.get('size', 0) / 1e6:.2f} | {inside} |")
    return lines


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("write")
    sub.add_parser("check")
    p_fetch = sub.add_parser("fetch")
    p_fetch.add_argument("dest")
    p_fetch.add_argument("--without-built", action="store_true", help="leave out files built in CI (the crisis screen)")
    p_table = sub.add_parser("table")
    p_table.add_argument("ipa", nargs="?")
    p_set = sub.add_parser("set-file")
    p_set.add_argument("model")
    p_set.add_argument("--url", required=True)
    p_set.add_argument("--sha256", required=True)
    p_set.add_argument("--size", type=int, required=True)
    p_set.add_argument("--licence", required=True)
    p_set.add_argument("--licence-url", default="")
    p_set.add_argument("--version", default="")
    p_set.add_argument("--local", default="")
    args = parser.parse_args(argv)
    bridge = json.loads(BRIDGE.read_text())
    if args.cmd == "write":
        save(build(bridge, load() if MANIFEST.exists() else None))
        print(f"wrote {MANIFEST}")
        return 0
    manifest = load()
    if args.cmd == "check":
        found = problems(manifest, bridge)
        if manifest != build(bridge, manifest):
            found.append("PhoneModels/phone_models.json is not what `phone_models.py write` makes from the Bridge's pins")
        for p in found:
            print(f"PROBLEM  {p}", file=sys.stderr)
        if not found:
            print(f"phone_models.json: ok ({sum(len(m['files']) for m in manifest['models'])} files)")
        return 1 if found else 0
    if args.cmd == "fetch":
        for local in prune(manifest, Path(args.dest)):
            print(f"removed {local}: not a bundled file of the manifest")
        total = fetch(manifest, Path(args.dest), built=not args.without_built)
        print(f"bundled model files in {args.dest}: {total} bytes ({total / 1e6:.1f} MB), SHA-256 checked")
        return 0
    if args.cmd == "table":
        print("\n".join(table(manifest, args.ipa)))
        return 0
    model = next((m for m in manifest["models"] if m["id"] == args.model), None)
    if model is None:
        print(f"no model {args.model!r}", file=sys.stderr)
        return 1
    local = args.local or (model["files"][0]["local"] if model["files"] else f"{args.model}/{PurePosixPath(args.url).name}")
    model["files"] = [{"local": local, "url": args.url, "sha256": args.sha256.lower(), "size": args.size}]
    model.update(licence=args.licence, licence_url=args.licence_url or args.url, version=args.version or args.url)
    model.pop("pending", None)
    found = problems(manifest)
    if found:
        print("\n".join(f"PROBLEM  {p}" for p in found), file=sys.stderr)
        return 1
    save(manifest)
    print(f"{args.model}: set; run check")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
