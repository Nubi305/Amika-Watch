"""Lite Amika's on-device models, served to the iPhone: Kokoro voice (FluidAudio's CoreML conversion), its G2P and
lexicon, and Silero VAD (docs/LITE.md, docs/REUSE.md section 1 item 2).

The iPhone never talks to Hugging Face. It asks the Bridge, with its API key, for the pinned files in
bridge/model_manifest.json (repo, commit, path, size, SHA-256 of every file), checks each one's SHA-256 again itself,
and puts them where FluidAudio looks, so FluidAudio finds them and downloads nothing.

The Bridge fetches a file from huggingface.co the first time it is asked for (or all at once with
`python -m bridge.model_files fetch`), always at the pinned commit, and keeps it only if its size and SHA-256 match
the manifest. Files are stored by SHA-256 under MODEL_DIR (default: amika-watch-bridge/models/). Range requests are
served (a cut download resumes). Hugging Face is free and needs no account for these public repos (R-001).

To move to newer models: change the commit, rebuild the manifest from the repo's tree at that commit, run the iPhone
on it. Nothing else here changes.
"""
from __future__ import annotations

import asyncio
import hashlib
import json
import logging
import os
import re
import sys
from pathlib import Path
from typing import AsyncIterator, Awaitable, Callable

from fastapi import FastAPI
from fastapi.responses import FileResponse, JSONResponse

from .features import AppContext
from .logging_setup import log_event

MANIFEST_PATH = Path(__file__).with_name("model_manifest.json")
HF_BASE = "https://huggingface.co"
SHA256 = re.compile(r"^[0-9a-f]{64}$")

# url -> async chunks of the body (tests inject a fake; the real one is httpx, following Hugging Face's redirect).
Fetcher = Callable[[str], AsyncIterator[bytes]]


def load_manifest(path: Path = MANIFEST_PATH) -> list[dict]:
    entries = json.loads(path.read_text())
    for e in entries:
        if not SHA256.match(e["sha256"]) or e["size"] <= 0 or ".." in e["local"].split("/") or e["local"].startswith("/"):
            raise ValueError(f"bad manifest entry: {e.get('local')}")
    return entries


async def httpx_fetch(url: str) -> AsyncIterator[bytes]:
    import httpx

    async with httpx.AsyncClient(follow_redirects=True, timeout=httpx.Timeout(60.0)) as client:
        async with client.stream("GET", url, headers={"User-Agent": "amika-bridge"}) as response:
            response.raise_for_status()
            async for chunk in response.aiter_bytes(1 << 20):
                yield chunk


def _sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


class ModelFileError(Exception):
    def __init__(self, error: str) -> None:
        super().__init__(error)
        self.error = error


class ModelStore:
    def __init__(self, root: Path, manifest: list[dict], fetcher: Fetcher = httpx_fetch) -> None:
        self.root = root
        self.manifest = manifest
        self.by_sha = {e["sha256"]: e for e in manifest}
        self.fetcher = fetcher
        self._locks: dict[str, asyncio.Lock] = {}
        self._verified: set[str] = set()  # hashed since this Bridge started: a file changed on disk is caught once

    def path(self, sha256: str) -> Path:
        return self.root / sha256

    def ready(self, sha256: str) -> bool:
        p = self.path(sha256)
        return p.is_file() and p.stat().st_size == self.by_sha[sha256]["size"]

    async def ensure(self, sha256: str) -> Path:
        """The verified file, fetched from Hugging Face at the pinned commit if it isn't here yet."""
        entry = self.by_sha.get(sha256)
        if entry is None:
            raise ModelFileError("unknown_model_file")
        lock = self._locks.setdefault(sha256, asyncio.Lock())
        async with lock:
            if self.ready(sha256):
                if sha256 in self._verified or await asyncio.to_thread(_sha256_of, self.path(sha256)) == sha256:
                    self._verified.add(sha256)
                    return self.path(sha256)
                self.path(sha256).unlink(missing_ok=True)  # right size, wrong bytes: fetch it again
            self.root.mkdir(parents=True, exist_ok=True)
            tmp = self.root / f".{sha256}.part"
            url = f"{HF_BASE}/{entry['repo']}/resolve/{entry['revision']}/{entry['path']}"
            digest, size = hashlib.sha256(), 0
            try:
                with tmp.open("wb") as out:
                    async for chunk in self.fetcher(url):
                        size += len(chunk)
                        if size > entry["size"]:
                            raise ModelFileError("model_file_mismatch")
                        digest.update(chunk)
                        out.write(chunk)
            except ModelFileError:
                tmp.unlink(missing_ok=True)
                raise
            except Exception as exc:  # network, HTTP status: the iPhone retries later
                tmp.unlink(missing_ok=True)
                raise ModelFileError("model_fetch_failed") from exc
            if size != entry["size"] or digest.hexdigest() != sha256:
                tmp.unlink(missing_ok=True)
                raise ModelFileError("model_file_mismatch")
            os.replace(tmp, self.path(sha256))
            self._verified.add(sha256)
            return self.path(sha256)

    def listing(self) -> dict:
        files = [{"group": e["group"], "local": e["local"], "size": e["size"], "sha256": e["sha256"],
                  "repo": e["repo"], "revision": e["revision"], "path": e["path"], "ready": self.ready(e["sha256"])}
                 for e in self.manifest]
        return {"files": files, "total_bytes": sum(f["size"] for f in files),
                "ready_bytes": sum(f["size"] for f in files if f["ready"])}


STATUS = {"unknown_model_file": 404, "model_file_mismatch": 502, "model_fetch_failed": 502, "models_off": 404}


def register(app: FastAPI, ctx: AppContext) -> None:
    root = ctx.settings.model_dir
    store = ModelStore(root, load_manifest()) if root else None  # tests swap store.fetcher
    ctx.state["model_store"] = store

    @app.get("/models/manifest", dependencies=ctx.authed)
    async def manifest():
        if store is None:
            return JSONResponse({"error": "models_off"}, status_code=404)
        return store.listing()

    @app.get("/models/files/{sha256}", dependencies=ctx.authed)
    async def model_file(sha256: str):
        if store is None:
            return JSONResponse({"error": "models_off"}, status_code=404)
        try:
            path = await store.ensure(sha256)
        except ModelFileError as exc:
            log_event(ctx.logger, "model file", logging.WARNING, event="model_file", error_kind=exc.error)
            return JSONResponse({"error": exc.error}, status_code=STATUS[exc.error])
        return FileResponse(path, media_type="application/octet-stream")


async def fetch_all(store: ModelStore, out=sys.stdout) -> int:
    failed = 0
    for sha in dict.fromkeys(e["sha256"] for e in store.manifest):
        try:
            await store.ensure(sha)
        except ModelFileError as exc:
            failed += 1
            print(f"{store.by_sha[sha]['local']}: {exc.error}", file=out)
    listing = store.listing()
    print(f"{listing['ready_bytes']} of {listing['total_bytes']} bytes ready in {store.root}", file=out)
    return 1 if failed else 0


if __name__ == "__main__":  # python -m bridge.model_files fetch
    from .config import load_settings

    if sys.argv[1:] != ["fetch"]:
        print("usage: python -m bridge.model_files fetch")
        sys.exit(2)
    settings = load_settings()
    sys.exit(asyncio.run(fetch_all(ModelStore(settings.model_dir, load_manifest()))))
