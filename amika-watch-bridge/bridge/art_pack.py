"""Amika's art from your PC (docs/ALIVE.md "Art from your PC"). The apps are built by CI and a CI build can never
contain the private art (D-009), so the Bridge serves the pack the art tools wrote on this PC to the paired apps:

GET /art/manifest                -> {schema: "amika-art-pack/1", version, targets: {<target>: {method, files:
                                    [{name, sha256, bytes}]}}}; 404 {"error": "no_art_pack"} when there is none
GET /art/file/{target}/{name}    -> one file of a target, by a name its manifest lists

The folder is ART_PACK_DIR (default art/out/alive in this checkout, git-ignored). Each target is either
<dir>/<target>/ or the art tools' own layout <dir>/<method>/<target>/ (method "layers" first, then "pose"). A target
is served only whole: its manifest.json must be amika-alive/1 for that target, and every file it names (base, layer
patches, sequence frames) must be a plain PNG name present in the folder, a regular file inside it (a symlink out of
the folder is refused). Names are never taken from the request: a file is served only if the manifest lists it.

`version` is a SHA-256 over every target's file hashes: the iPhone downloads again only when it changes. A file's
hash is kept by (path, modification time, size, inode), so a request reads and hashes only what changed since the
last one; the handlers are plain functions, so the file work runs off the event loop.

Like every route, both need the key. They are also LAN/tailnet only whatever BRIDGE_LAN_ONLY says: the art is
private, so each route checks the caller itself (ops.is_local_client) and answers 403 `public_ip` to anyone else.
Logs carry counts and error kinds only: never a target, a file name, a size or the folder (bridge/logging_setup.py
also strips them from request paths). Responses are `Cache-Control: no-store`.
"""
from __future__ import annotations

import hashlib
import json
import logging
import re
from dataclasses import dataclass
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse, Response

from .logging_setup import hash_ip, log_event
from .ops import is_local_client

SCHEMA = "amika-art-pack/1"
ALIVE_SCHEMA = "amika-alive/1"
# art/MANIFEST.md's targets, in the order the index lists them.
TARGETS = ("phone", "watch-40", "watch-41", "watch-42", "watch-44", "watch-45", "watch-46", "watch-49")
METHODS = ("layers", "pose")
MANIFEST = "manifest.json"
MAX_FILE_BYTES = 16 * 1024 * 1024
MAX_FILES = 512  # per target, manifest included: the apps' ArtPackIndex.maxFiles (256 before art pack v9)
_NAME = re.compile(r"[a-z0-9][a-z0-9_\-]{0,95}\.png")


def valid_name(name: object) -> bool:
    """A file name a manifest may use: matched whole (no trailing newline slips through)."""
    return isinstance(name, str) and _NAME.fullmatch(name) is not None
NO_STORE = {"Cache-Control": "no-store", "X-Content-Type-Options": "nosniff"}


@dataclass(frozen=True)
class PackFile:
    name: str
    path: Path
    sha256: str
    size: int


@dataclass(frozen=True)
class PackTarget:
    target: str
    method: str | None
    files: tuple[PackFile, ...]


def _named_files(manifest: dict) -> list[str] | None:
    """Every image file the manifest names (base, layer states, sequence frames, groups), first-seen order; None if any name
    is not a plain PNG name."""
    names: list[str] = [manifest.get("base")]
    layers = manifest.get("layers")
    if not isinstance(layers, dict):
        return None
    for layer in layers.values():
        states = layer.get("states") if isinstance(layer, dict) else None
        if not isinstance(states, dict):
            return None
        names += [s.get("file") for s in states.values() if isinstance(s, dict)]
    sequences = manifest.get("sequences") or {}
    if not isinstance(sequences, dict):
        return None
    for sequence in sequences.values():
        frames = sequence.get("frames") if isinstance(sequence, dict) else None
        if not isinstance(frames, list):
            return None
        names += [f.get("file") for f in frames if isinstance(f, dict)]
    groups = manifest.get("groups") or []  # art/MANIFEST.md "Groups": body, head and hair layers (optional)
    if not isinstance(groups, list):
        return None
    names += [g.get("file") for g in groups if isinstance(g, dict)]
    out: list[str] = []
    for name in names:
        if name is None:
            continue
        if not valid_name(name):
            return None
        if name not in out:
            out.append(name)
    return out


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


# A file's hash by path, kept while its (mtime, size, inode) stay the same. Bounded: one pack is at most 8 targets of
# 512 files (4096, the bound); anything past that is a folder that keeps changing, and the cache starts over.
_HASHES: dict[str, tuple[tuple[int, int, int], str]] = {}
_HASHES_MAX = 4096


def clear_cache() -> None:
    _HASHES.clear()


def _file(folder: Path, name: str) -> PackFile | None:
    path = folder / name
    try:
        if path.is_symlink() or not path.is_file() or path.resolve().parent != folder.resolve():
            return None
        stat = path.stat()
        if not stat.st_size or stat.st_size > MAX_FILE_BYTES:  # the apps refuse an empty file
            return None
        key = (stat.st_mtime_ns, stat.st_size, stat.st_ino)
        kept = _HASHES.get(str(path))
        if kept is not None and kept[0] == key:
            return PackFile(name, path, kept[1], stat.st_size)
        data = path.read_bytes()
    except OSError:
        return None
    if not data or len(data) > MAX_FILE_BYTES:
        return None
    digest = _sha256(data)
    if len(data) == stat.st_size:  # a file caught mid-write is hashed as read and not remembered
        if len(_HASHES) >= _HASHES_MAX:
            _HASHES.clear()
        _HASHES[str(path)] = (key, digest)
    return PackFile(name, path, digest, len(data))


def load_target(folder: Path, target: str) -> PackTarget | None:
    """One target, or None if it cannot be served whole."""
    manifest_file = _file(folder, MANIFEST)
    if manifest_file is None:
        return None
    try:
        manifest = json.loads(manifest_file.path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if not isinstance(manifest, dict) or manifest.get("schema") != ALIVE_SCHEMA or manifest.get("target") != target:
        return None
    names = _named_files(manifest)
    if not names or len(names) + 1 > MAX_FILES:  # the manifest counts too (the apps' limit is per target)
        return None
    files = [manifest_file]
    for name in names:
        f = _file(folder, name)
        if f is None:
            return None
        files.append(f)
    method = manifest.get("method") if manifest.get("method") in METHODS else None
    return PackTarget(target, method, tuple(files))


def scan(root: Path | None) -> dict[str, PackTarget]:
    """Every target found under `root`, flat (<root>/<target>) before the art tools' layout (<root>/<method>/<target>)."""
    if root is None or not root.is_dir():
        return {}
    found: dict[str, PackTarget] = {}
    for target in TARGETS:
        for folder in [root / target] + [root / method / target for method in METHODS]:
            if folder.is_dir():
                loaded = load_target(folder, target)
                if loaded is not None:
                    found[target] = loaded
                    break
    return found


def version(targets: dict[str, PackTarget]) -> str:
    h = hashlib.sha256()
    for target in sorted(targets):
        for f in targets[target].files:
            h.update(f"{target}/{f.name}:{f.sha256}\n".encode())
    return h.hexdigest()


def index(targets: dict[str, PackTarget]) -> dict:
    return {
        "schema": SCHEMA,
        "version": version(targets),
        "targets": {
            t.target: {"method": t.method, "files": [{"name": f.name, "sha256": f.sha256, "bytes": f.size} for f in t.files]}
            for t in (targets[name] for name in TARGETS if name in targets)
        },
    }


def register(app: FastAPI, ctx) -> None:
    def root() -> Path | None:
        if "art_pack_dir" in ctx.state:
            return ctx.state["art_pack_dir"]
        return getattr(ctx.settings, "art_pack_dir", None)

    def error(status: int, kind: str) -> JSONResponse:
        log_event(ctx.logger, "art_pack", logging.INFO if kind == "no_art_pack" else logging.WARNING,
                  event="art_pack", status=status, error_kind=kind)
        return JSONResponse({"error": kind}, status_code=status, headers=NO_STORE)

    def refused(request: Request) -> JSONResponse | None:
        """The art never leaves the LAN or the tailnet, with BRIDGE_LAN_ONLY on or off."""
        if is_local_client(request.scope):
            return None
        client = request.scope.get("client")
        log_event(ctx.logger, "art_pack", logging.WARNING, event="art_pack", status=403, error_kind="public_ip",
                  ip_hash=hash_ip(client[0] if client else None))
        return JSONResponse({"error": "forbidden"}, status_code=403, headers=NO_STORE)

    # Plain functions: FastAPI runs them in its thread pool, so reading and hashing files never blocks the event loop.
    @app.get("/art/manifest", dependencies=ctx.authed)
    def art_manifest(request: Request):
        if (no := refused(request)) is not None:
            return no
        targets = scan(root())
        if not targets:
            return error(404, "no_art_pack")
        body = index(targets)
        log_event(ctx.logger, "art_pack", event="art_pack", status=200, count=len(targets),
                  items=sum(len(t.files) for t in targets.values()))
        return JSONResponse(body, headers=NO_STORE)

    @app.get("/art/file/{target}/{name}", dependencies=ctx.authed)
    def art_file(target: str, name: str, request: Request):
        if (no := refused(request)) is not None:
            return no
        if target not in TARGETS or not (name == MANIFEST or valid_name(name)):
            return error(404, "not_found")
        targets = scan(root())
        if not targets:
            return error(404, "no_art_pack")
        pack_target = targets.get(target)
        f = next((f for f in pack_target.files if f.name == name), None) if pack_target else None
        if f is None:
            return error(404, "not_found")
        try:
            data = f.path.read_bytes()
        except OSError:
            return error(404, "not_found")
        if len(data) != f.size:  # rewritten since it was listed: the next index has it
            return error(404, "not_found")
        kind = "application/json" if name == MANIFEST else "image/png"
        return Response(content=data, media_type=kind, headers=NO_STORE)
