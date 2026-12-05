"""A pinned GGUF file as an Ollama model (docs/briefs/phone-bakeoff.md): her phone's mind is a GGUF file that
llama.cpp runs on the iPhone, so the character measure scores that exact file through Ollama.

    python tools/gguf_model.py create --name phone-gemma3-q4km --url URL --sha256 HEX [--like gemma3:4b] --dir DIR
    python tools/gguf_model.py fetch 'NAME=URL@SHA256[@LIKE]' --dir DIR   # only the file, checked; prints its path
    python tools/gguf_model.py info FILE.gguf          # architecture, file type, tensors, chat template (and its hash)
    python tools/gguf_model.py spec 'NAME=URL@SHA256[@LIKE]'   # check one `models` entry of character.yml

`create` downloads the file (resuming, a few tries), checks its SHA-256 (a mismatch stops it: the file is not the
pinned one), writes a Modelfile and runs `ollama create NAME -f Modelfile`. With `--like TAG` the Modelfile takes
that Ollama library model's chat template, parameters, renderer and parser from the registry (small files only, not
its weights), so the pinned file and the library model read the same prompt and only the weights differ. Without
it, Ollama picks the template from the file's own `tokenizer.chat_template`. Either way the Modelfile and Ollama's
own `show --modelfile` are printed for the record.

Only public Hugging Face files (https://huggingface.co/ORG/REPO/resolve/REV/FILE.gguf): no gated download, no key.
Free models only (R-001): the licence is named where the model is chosen (docs/PERF.md), not here.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import struct
import subprocess
import sys
import time
import urllib.request
from pathlib import Path
from typing import Any, BinaryIO, Callable, Optional

NAME = r"[a-z0-9][a-z0-9._-]{0,40}"
TAG = NAME + r"(?::[a-z0-9][a-z0-9._-]{0,30})?"
URL = r"https://huggingface\.co/[A-Za-z0-9][A-Za-z0-9._-]{0,95}/[A-Za-z0-9][A-Za-z0-9._-]{0,95}/resolve/[A-Za-z0-9._-]{1,64}/[A-Za-z0-9][A-Za-z0-9._/-]{0,200}\.gguf"
SPEC = re.compile(rf"({NAME})=({URL})@([0-9a-f]{{64}})(?:@({TAG}))?")
REGISTRY = "https://registry.ollama.ai"


class SpecError(ValueError):
    pass


def parse_spec(entry: str) -> dict:
    """One `models` entry: a plain Ollama tag, or NAME=URL@SHA256[@LIKE] (a pinned GGUF made an Ollama model NAME)."""
    entry = entry.strip()
    if re.fullmatch(TAG, entry):
        return {"model": entry, "url": "", "sha256": "", "like": ""}
    match = SPEC.fullmatch(entry)
    if not match or ".." in match.group(2):
        raise SpecError(f"not an Ollama tag nor NAME=URL@SHA256[@LIKE]: {entry!r}")
    name, url, sha, like = match.groups()
    return {"model": name, "url": url, "sha256": sha, "like": like or ""}


# --- the file ---------------------------------------------------------------------------------------------------

def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 22), b""):
            digest.update(block)
    return digest.hexdigest()


def download(url: str, dest: Path, tries: int = 4, opener: Callable[..., Any] = urllib.request.urlopen) -> None:
    """Into dest, resuming a part file after a dropped connection (HTTP Range)."""
    part = dest.with_name(dest.name + ".part")
    for attempt in range(1, tries + 1):
        have = part.stat().st_size if part.exists() else 0
        request = urllib.request.Request(url, headers={"User-Agent": "amika-gguf-model", **({"Range": f"bytes={have}-"} if have else {})})
        try:
            with opener(request, timeout=120) as response:  # noqa: S310 (https only: the spec allows nothing else)
                status = getattr(response, "status", 200)
                mode = "ab" if have and status == 206 else "wb"
                with part.open(mode) as out:
                    shutil.copyfileobj(response, out, 1 << 22)
            part.replace(dest)
            return
        except OSError as error:  # urllib's errors are OSErrors
            print(f"download try {attempt} of {tries} failed: {error}", file=sys.stderr)
            if attempt == tries:
                raise
            time.sleep(5 * attempt)


def fetch(url: str, sha256: str, folder: Path, **kwargs: Any) -> Path:
    folder.mkdir(parents=True, exist_ok=True)
    dest = folder / url.rsplit("/", 1)[1]
    if not (dest.exists() and sha256_of(dest) == sha256):
        download(url, dest, **kwargs)
    got = sha256_of(dest)
    if got != sha256:
        dest.unlink()
        raise SystemExit(f"SHA-256 mismatch for {url}: got {got}, pinned {sha256}: not the pinned file, stopped")
    return dest


# --- what the file says about itself (the GGUF header) -----------------------------------------------------------

_SCALARS = {0: "<B", 1: "<b", 2: "<H", 3: "<h", 4: "<I", 5: "<i", 6: "<f", 7: "<?", 10: "<Q", 11: "<q", 12: "<d"}
FILE_TYPES = {0: "F32", 1: "F16", 2: "Q4_0", 3: "Q4_1", 7: "Q8_0", 8: "Q5_0", 9: "Q5_1", 10: "Q2_K", 11: "Q3_K_S",
              12: "Q3_K_M", 13: "Q3_K_L", 14: "Q4_K_S", 15: "Q4_K_M", 16: "Q5_K_S", 17: "Q5_K_M", 18: "Q6_K", 32: "BF16"}


def _read(handle: BinaryIO, fmt: str) -> Any:
    size = struct.calcsize(fmt)
    data = handle.read(size)
    if len(data) != size:
        raise ValueError("GGUF header cut short")
    return struct.unpack(fmt, data)[0]


def _string(handle: BinaryIO) -> str:
    return handle.read(_read(handle, "<Q")).decode("utf-8", "replace")


def _value(handle: BinaryIO, kind: int, keep: bool) -> Any:
    if kind in _SCALARS:
        return _read(handle, _SCALARS[kind])
    if kind == 8:
        return _string(handle)
    if kind == 9:
        inner, count = _read(handle, "<I"), _read(handle, "<Q")
        if not keep and inner in _SCALARS:  # a token table: skip it without reading it value by value
            handle.seek(struct.calcsize(_SCALARS[inner]) * count, 1)
            return f"[{count} items]"
        values = [_value(handle, inner, keep) for _ in range(count)]
        return values if keep else f"[{count} items]"
    raise ValueError(f"unknown GGUF value type {kind}")


def gguf_info(path: Path) -> dict:
    """The header's keys (arrays shortened), the tensor count and names' prefixes, the file type by name."""
    with path.open("rb") as handle:
        if handle.read(4) != b"GGUF":
            raise ValueError(f"{path} is not a GGUF file")
        version = _read(handle, "<I")
        tensors, keys = _read(handle, "<Q"), _read(handle, "<Q")
        meta: dict[str, Any] = {}
        for _ in range(keys):
            key = _string(handle)
            meta[key] = _value(handle, _read(handle, "<I"), keep=False)
        prefixes: dict[str, int] = {}
        for _ in range(tensors):
            name = _string(handle)
            dims = _read(handle, "<I")
            handle.seek(8 * dims + 4 + 8, 1)
            prefix = name.split(".", 1)[0]
            prefixes[prefix] = prefixes.get(prefix, 0) + 1
    template = meta.get("tokenizer.chat_template") or ""
    kind = meta.get("general.file_type")
    return {"version": version, "tensors": tensors, "tensor_prefixes": prefixes,
            "architecture": meta.get("general.architecture"), "name": meta.get("general.name"),
            "file_type": FILE_TYPES.get(kind, kind), "license": meta.get("general.license"),
            "context_length": next((v for k, v in meta.items() if k.endswith(".context_length")), None),
            "chat_template_sha256": hashlib.sha256(template.encode()).hexdigest() if template else None,
            "chat_template": template, "size_bytes": path.stat().st_size}


# --- the Modelfile ------------------------------------------------------------------------------------------------

def registry_get(path: str, accept: str = "") -> bytes:
    request = urllib.request.Request(REGISTRY + path, headers={"Accept": accept} if accept else {})
    with urllib.request.urlopen(request, timeout=60) as response:  # noqa: S310 (a fixed https host)
        return response.read()


def like_parts(tag: str, get: Callable[..., bytes] = registry_get) -> dict:
    """An Ollama library model's template, parameters, system prompt, renderer and parser: its small layers only."""
    model, _, version = tag.partition(":")
    repo = model if "/" in model else f"library/{model}"
    manifest = json.loads(get(f"/v2/{repo}/manifests/{version or 'latest'}",
                              "application/vnd.docker.distribution.manifest.v2+json"))
    parts: dict[str, Any] = {"template": None, "params": {}, "system": None, "renderer": None, "parser": None}
    for layer in manifest.get("layers", []):
        kind = layer.get("mediaType", "").rsplit(".", 1)[-1]
        if kind in ("template", "system"):
            parts[kind] = get(f"/v2/{repo}/blobs/{layer['digest']}").decode("utf-8")
        elif kind == "params":
            parts["params"] = json.loads(get(f"/v2/{repo}/blobs/{layer['digest']}"))
    config = manifest.get("config") or {}
    if config.get("digest"):
        data = json.loads(get(f"/v2/{repo}/blobs/{config['digest']}"))
        parts["renderer"], parts["parser"] = data.get("renderer") or None, data.get("parser") or None
    return parts


def modelfile(gguf: Path, parts: Optional[dict] = None) -> str:
    lines = [f"FROM {gguf}"]
    parts = parts or {}
    for key in ("template", "system"):
        text = parts.get(key)
        if text:
            if '"""' in text:
                raise ValueError(f"the {key} holds triple quotes; a Modelfile cannot carry it")
            lines.append(f'{key.upper()} """{text}"""')
    for key, value in (parts.get("params") or {}).items():
        for item in value if isinstance(value, list) else [value]:
            shown = json.dumps(item) if isinstance(item, str) and (" " in item or not item) else item
            if isinstance(shown, bool):
                shown = str(shown).lower()
            lines.append(f"PARAMETER {key} {shown}")
    for key in ("renderer", "parser"):
        if parts.get(key):
            lines.append(f"{key.upper()} {parts[key]}")
    return "\n".join(lines) + "\n"


def create(args: argparse.Namespace) -> int:
    spec = parse_spec(f"{args.name}={args.url}@{args.sha256}" + (f"@{args.like}" if args.like else ""))
    folder = Path(args.dir)
    started = time.monotonic()
    gguf = fetch(spec["url"], spec["sha256"], folder)
    info = gguf_info(gguf)
    shown = {k: v for k, v in info.items() if k != "chat_template"}
    print(f"fetched {gguf.name} in {time.monotonic() - started:.0f} s, SHA-256 checked: {json.dumps(shown)}")
    parts = like_parts(spec["like"]) if spec["like"] else None
    text = modelfile(gguf, parts)
    (folder / f"{spec['model']}.Modelfile").write_text(text, encoding="utf-8")
    (folder / f"{spec['model']}.json").write_text(json.dumps({**spec, **info}, indent=1), encoding="utf-8")
    print(f"--- Modelfile ({'template, parameters from ' + spec['like'] if parts else 'the file own template'}) ---")
    print(text)
    subprocess.run(["ollama", "create", spec["model"], "-f", str(folder / f"{spec['model']}.Modelfile")], check=True)
    shown = subprocess.run(["ollama", "show", "--modelfile", spec["model"]], capture_output=True, text=True)
    print("--- ollama show --modelfile ---")
    print("\n".join(line for line in shown.stdout.splitlines() if not line.startswith("LICENSE"))[:4000])
    if not args.keep:
        gguf.unlink()  # Ollama keeps its own copy as a blob
    return 0


def main(argv: Optional[list[str]] = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    make = sub.add_parser("create")
    make.add_argument("--name", required=True)
    make.add_argument("--url", required=True)
    make.add_argument("--sha256", required=True)
    make.add_argument("--like", default="")
    make.add_argument("--dir", required=True)
    make.add_argument("--keep", action="store_true", help="keep the downloaded file (Ollama has its own copy)")
    get = sub.add_parser("fetch", help="only fetch and check one entry's file; prints its path")
    get.add_argument("entry")
    get.add_argument("--dir", required=True)
    info = sub.add_parser("info")
    info.add_argument("file")
    info.add_argument("--template", action="store_true", help="print the chat template too")
    spec = sub.add_parser("spec")
    spec.add_argument("entry")
    args = parser.parse_args(argv)
    if args.command == "create":
        return create(args)
    if args.command == "fetch":
        spec = parse_spec(args.entry)
        if not spec["url"]:
            print(f"{args.entry} is an Ollama tag, not a pinned file", file=sys.stderr)
            return 1
        print(fetch(spec["url"], spec["sha256"], Path(args.dir)))
        return 0
    if args.command == "info":
        data = gguf_info(Path(args.file))
        if not args.template:
            data.pop("chat_template")
        print(json.dumps(data, indent=1))
        return 0
    try:
        print(json.dumps(parse_spec(args.entry)))
    except SpecError as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
