"""llama.cpp's prebuilt release for this runner (docs/briefs/phone-bakeoff.md): one pinned tag, so the files are run by
the same llama.cpp the phone's app pins (phone-mind).

    python tools/llama_release.py --tag b13004 --platform macos-arm64 --dir ~/llama >> "$GITHUB_ENV"

Finds the release asset whose name holds the platform (llama-<tag>-bin-<platform>.zip or .tar.gz), unpacks it and
prints the binaries' paths as LLAMA_SERVER=..., LLAMA_BENCH=..., LLAMA_COMPLETION=... (llama-cli when the release has
no llama-completion) and the library folder as LD_LIBRARY_PATH / DYLD_LIBRARY_PATH. GH_TOKEN, when set, is sent to the
GitHub API (its rate limit). Everything else goes to stderr.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import stat
import sys
import tarfile
import urllib.request
import zipfile
from pathlib import Path
from typing import Callable, Optional

API = "https://api.github.com/repos/ggml-org/llama.cpp/releases/tags/"
TOOLS = {"LLAMA_SERVER": ("llama-server",), "LLAMA_BENCH": ("llama-bench",), "LLAMA_COMPLETION": ("llama-completion", "llama-cli")}


def pick_asset(release: dict, platform: str) -> dict:
    wanted = re.compile(rf"bin-{re.escape(platform)}\.(zip|tar\.gz)$", re.I)
    for asset in release.get("assets", []):
        if wanted.search(asset["name"]):
            return asset
    names = [a["name"] for a in release.get("assets", [])]
    raise SystemExit(f"no {platform} build in llama.cpp {release.get('tag_name')}: {names}")


def get(url: str, token: str = "") -> bytes:
    headers = {"User-Agent": "amika-llama-release", **({"Authorization": f"Bearer {token}"} if token and "api.github.com" in url else {})}
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=300) as response:  # noqa: S310 (fixed https hosts)
        return response.read()


def unpack(archive: Path, folder: Path) -> None:
    if archive.name.endswith(".zip"):
        with zipfile.ZipFile(archive) as z:
            z.extractall(folder)  # noqa: S202 (llama.cpp's own release)
    else:
        with tarfile.open(archive) as t:
            t.extractall(folder, filter="data")


def binaries(folder: Path) -> dict[str, str]:
    found = {}
    for key, names in TOOLS.items():
        for name in names:
            hits = sorted(p for p in folder.rglob(name) if p.is_file())
            if hits:
                hits[0].chmod(hits[0].stat().st_mode | stat.S_IXUSR)
                found[key] = str(hits[0])
                break
    missing = set(TOOLS) - set(found)
    if missing:
        raise SystemExit(f"the release lacks {sorted(missing)}")
    return found


def main(argv: Optional[list[str]] = None, fetch: Callable[..., bytes] = get) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--platform", required=True, help="ubuntu-x64, macos-arm64, ...")
    parser.add_argument("--dir", required=True)
    args = parser.parse_args(argv)
    if not re.fullmatch(r"b\d{3,6}", args.tag):
        raise SystemExit(f"not a llama.cpp release tag: {args.tag}")
    release = json.loads(fetch(API + args.tag, os.environ.get("GH_TOKEN", "")))
    asset = pick_asset(release, args.platform)
    folder = Path(args.dir).expanduser()
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    archive = folder / asset["name"]
    archive.write_bytes(fetch(asset["browser_download_url"]))
    unpack(archive, folder)
    found = binaries(folder)
    print(f"llama.cpp {args.tag}: {asset['name']}", file=sys.stderr)
    for key, path in found.items():
        print(f"{key}={path}")
    lib = str(Path(found["LLAMA_SERVER"]).parent)
    print(f"LD_LIBRARY_PATH={lib}")
    print(f"DYLD_LIBRARY_PATH={lib}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
