"""Renames exported xcresult attachments to their test-given names: name_screens.py DIR...
`xcresulttool export attachments` writes UUID file names plus a manifest.json; the log is easier to read with
"design-dark-digest.png". Tolerant: anything unexpected is left as it is."""
import json
import re
import sys
from pathlib import Path


def rename_all(folder):
    """Renames the attachments listed in folder/manifest.json; returns the new names."""
    folder = Path(folder)
    manifest = folder / "manifest.json"
    if not manifest.exists():
        return []
    try:
        tests = json.loads(manifest.read_text())
    except ValueError:
        return []
    renamed = []
    for test in tests if isinstance(tests, list) else []:
        for attachment in test.get("attachments", []):
            exported = folder / attachment.get("exportedFileName", "")
            human = attachment.get("suggestedHumanReadableName", "")
            if exported.is_file() and human:
                safe = re.sub(r"[^A-Za-z0-9._-]+", "_", human)
                target = folder / (safe if safe.endswith(".png") else safe + ".png")
                if not target.exists():
                    exported.rename(target)
                    renamed.append(target.name)
    return renamed


if __name__ == "__main__":
    for arg in sys.argv[1:]:
        rename_all(arg)
