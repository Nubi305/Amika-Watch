"""Extracts the screenshots CI printed into a job log: screens_from_log.py JOB_LOG OUT_DIR"""
import base64
import re
import sys
from pathlib import Path

log, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
name, chunks, count = None, [], 0
for raw in log.read_text(errors="replace").splitlines():
    line = re.sub(r"^\S+Z ", "", raw)  # drop GitHub's timestamp prefix
    if line.startswith("SCREENSHOT-BEGIN "):
        name, chunks = line.split(" ", 1)[1].strip(), []
    elif line.startswith("SCREENSHOT-END") and name:
        target = out / (re.sub(r"[^A-Za-z0-9._-]+", "_", name).removesuffix(".png") + ".jpg")
        target.write_bytes(base64.b64decode("".join(chunks)))
        name, count = None, count + 1
    elif name:
        # Another program's words between two lines of a picture are not the picture: decoded with it, they cost a band of it.
        if re.fullmatch(r"[A-Za-z0-9+/]+={0,2}", line.strip()):
            chunks.append(line.strip())
        elif line.strip():
            print(f"a line inside {name} is not the picture's: left out")
print(f"{count} screenshots -> {out}")
