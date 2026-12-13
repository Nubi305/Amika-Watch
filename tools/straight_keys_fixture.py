"""Writes AmikaCore/Tests/AmikaCoreTests/Fixtures/store_before_straight.sqlite: her memory as memory.py at 17df1ce7
(before every rule read the apostrophe marks straightened) filed it, from made-up lines typed with curly and other
marks. Both ports' tests open it with today's code and check the one-time re-key (MemoryStore._rekey_marks /
rekeyMarks): one fact and one thread per thing he said, and "forget that" leaves nothing. Made-up text only.

    python3 tools/straight_keys_fixture.py   # needs git (reads memory.py at 17df1ce7)
"""
from __future__ import annotations

import importlib.util
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/store_before_straight.sqlite"
OLD = "17df1ce7"
# (minutes after the first line, what he said). The same driving test is said twice, curly and straight: the old
# reading filed them under two keys.
LINES = [
    (0, "You’re allergic, I remember now."),
    (1, "I’ve got my driving test on Friday."),
    (2, "I've got my driving test on Friday."),
    (3, "Please remember that I´m allergic to peanuts."),
    (4, "My sister’s wedding is on Saturday, I’m nervous."),
    (5, "I’ve got a job interview at the cannery on Thursday."),
    (6, "I love my nan‘s cooking."),
    (7, "Dad’s retiring next month, it’s a big change for him."),
]
START = datetime(2026, 11, 30, 10, 0, tzinfo=timezone.utc).timestamp()  # a Monday


def old_memory():
    source = subprocess.run(["git", "show", f"{OLD}:amika-brain/amika_brain/memory.py"], cwd=ROOT, check=True,
                            capture_output=True, text=True).stdout
    folder = Path(tempfile.mkdtemp())
    (folder / "memory_17df.py").write_text(source)
    sys.path.insert(0, str(ROOT / "amika-brain"))
    import amika_brain  # noqa: F401  the old module's relative imports resolve to today's package
    spec = importlib.util.spec_from_file_location("amika_brain.memory_17df", folder / "memory_17df.py")
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def main() -> None:
    memory = old_memory()
    OUT.unlink(missing_ok=True)
    store = memory.MemoryStore(OUT, clock=lambda: START)
    for minutes, said in LINES:
        at = START + 60 * minutes
        store.add_turn(f"t{minutes}", said, "Okay.", "Okay.", at=at)
        store.learn_from(said, at=at)
    # she asked about the interview, once, before the update
    store.db.execute("UPDATE threads SET state = 'asked', asked_at = ? WHERE text LIKE '%cannery%'", (START + 3600,))
    store.db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
    store.db.execute("PRAGMA journal_mode=DELETE")
    store.close()
    for extra in ("-wal", "-shm"):
        Path(str(OUT) + extra).unlink(missing_ok=True)
    print(f"wrote {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
