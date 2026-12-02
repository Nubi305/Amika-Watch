"""Renames exported xcresult attachments to their test-given names: name_screens.py DIR...
`xcresulttool export attachments` writes UUID file names plus a manifest.json; the log is easier to read with
"design-dark-digest.png". Tolerant: anything unexpected is left as it is."""
import json
import re
import sys
from pathlib import Path

for folder in map(Path, sys.argv[1:]):
    manifest = folder / "manifest.json"
    if not manifest.exists():
        continue
    try:
        tests = json.loads(manifest.read_text())
    except ValueError:
        continue
    for test in tests if isinstance(tests, list) else []:
        for attachment in test.get("attachments", []):
            exported = folder / attachment.get("exportedFileName", "")
            human = attachment.get("suggestedHumanReadableName", "")
            if exported.is_file() and human:
                safe = re.sub(r"[^A-Za-z0-9._-]+", "_", human)
                target = folder / (safe if safe.endswith(".png") else safe + ".png")
                if not target.exists():
                    exported.rename(target)
