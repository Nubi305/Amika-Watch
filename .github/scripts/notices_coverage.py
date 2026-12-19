"""Every model and package the apps ship is named in THIRD_PARTY_NOTICES.md, which the iPhone app shows at
Settings > About > Licenses (a licence condition: MIT and Apache-2.0 notices go with the app).

    python3 .github/scripts/notices_coverage.py      # prints what is missing; exit 1 if anything is

What it looks for (each "where: name", the name searched for as written):
- PhoneModels/phone_models.json: each model's repository and revision ("owner/repo@rev"), or its version as is;
- AmikaCore/Package.resolved: each pin's identity and version, both in one paragraph of the notices;
- the Package.swift files of AmikaCore, AmikaVoiceKit and MindLlama: each `.package(url:..., exact: ...)`;
- project.yml packages with a url: name and version;
- llama.cpp at tools/mind/fetch_llama_xcframework.sh's TAG;
- the names list (given_names.txt), the soul text tables (soul_text.json) and the Watch's Silero VAD licence file.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

NOTICES = "THIRD_PARTY_NOTICES.md"


def wanted(root: Path) -> list[str]:
    out: list[str] = []
    models = root / "PhoneModels/phone_models.json"
    if models.exists():
        for m in json.loads(models.read_text())["models"]:
            version = str(m.get("version", "")).split(" ")[0]
            repo, _, rev = version.partition("@")
            out.append(f"PhoneModels/phone_models.json: {repo}")
            if rev:
                out.append(f"PhoneModels/phone_models.json: {rev}")
    resolved = root / "AmikaCore/Package.resolved"
    if resolved.exists():
        for pin in json.loads(resolved.read_text()).get("pins", []):
            out.append(f"AmikaCore/Package.resolved: {pin['identity']} {pin['state'].get('version', '')}".rstrip())
    for manifest in ("AmikaCore/Package.swift", "AmikaVoiceKit/Package.swift", "AmikaCore/MindLlama/Package.swift"):
        path = root / manifest
        if path.exists():
            for url, version in re.findall(r'\.package\(url:\s*"([^"]+)",\s*exact:\s*"([^"]+)"', path.read_text()):
                out.append(f"{manifest}: {url.rstrip('/').removesuffix('.git').rsplit('/', 1)[-1]} {version}")
    project = root / "project.yml"
    if project.exists():
        text = project.read_text()
        block = text.split("\npackages:\n", 1)[1] if "\npackages:\n" in text else (text[10:] if text.startswith("packages:\n") else "")
        for name, body in re.findall(r"^  (\w[\w-]*):\n((?:    .*\n?)*)", block, re.M):
            url = re.search(r"^    url:\s*(\S+)", body, re.M)
            if url:
                version = re.search(r"^    (?:exactVersion|from|version):\s*(\S+)", body, re.M)
                out.append(f"project.yml: {name} {version.group(1) if version else ''}".rstrip())
    fetch = root / "tools/mind/fetch_llama_xcframework.sh"
    if fetch.exists():
        tag = re.search(r"^TAG=(\S+)", fetch.read_text(), re.M)
        if tag:
            out.append(f"tools/mind/fetch_llama_xcframework.sh: llama.cpp {tag.group(1)}")
    if (root / "AmikaCore/Sources/AmikaCore/Resources/given_names.txt").exists():
        out.append("AmikaCore/Sources/AmikaCore/Resources: given_names.txt")
    if (root / "AmikaCore/Sources/AmikaCore/Resources/soul_text.json").exists():
        out.append("AmikaCore/Sources/AmikaCore/Resources: soul_text.json")
    if (root / "AmikaWatch/Models/LICENSE-silero-vad.txt").exists():
        out.append("AmikaWatch/Models/LICENSE-silero-vad.txt: Silero")
    return out


def named(text: str, name: str) -> bool:
    """A name of two words ("swift-crypto 4.5.2") must have both words in one paragraph; one word anywhere."""
    words = name.split(" ")
    if len(words) == 1:
        return name in text
    return any(all(w in para for w in words) for para in re.split(r"\n\s*\n", text))


def missing(root: Path) -> list[str]:
    text = (root / NOTICES).read_text()
    return [w for w in wanted(root) if not named(text, w.split(": ", 1)[1])]


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    gaps = missing(root)
    for gap in gaps:
        print(f"{NOTICES} does not name {gap}")
    print(f"notices coverage: {len(wanted(root)) - len(gaps)} of {len(wanted(root))} named")
    return 1 if gaps else 0


if __name__ == "__main__":
    sys.exit(main())
