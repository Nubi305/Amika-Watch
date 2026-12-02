"""Disaster test (spec 21.2): a backup is made with backup.sh while the Bridge runs, .env and bridge.db are deleted,
the restore steps of README.md ("Restore:") are followed, and the Bridge answers /health, /talk and /chat/history as
before. backup.bat is not run here (no Windows): not measured."""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
from pathlib import Path

import pytest
from dotenv import dotenv_values
from fastapi.testclient import TestClient

from bridge.app import create_app
from bridge.config import ConfigError, load_settings
from bridge.logging_setup import setup_logging
from bridge.storage import Storage

BRIDGE = Path(__file__).resolve().parent.parent
KEY = "disaster-key-" + "d" * 40
TALK = {"session_id": "before-the-disaster", "text": "Remember the blue bike", "context": {"time": "2026-12-01T15:00:00-05:00"}}
posix_only = pytest.mark.skipif(sys.platform == "win32" or shutil.which("sh") is None, reason="needs a POSIX shell")


def start(home: Path, log_dir: Path) -> tuple[TestClient, Storage]:
    """What main.py does: .env -> settings -> the app on bridge.db (the env is read from the file, not os.environ)."""
    settings = load_settings({k: v for k, v in dotenv_values(home / ".env").items() if v is not None})
    storage = Storage(settings.db_path)
    app = create_app(settings, logger=setup_logging(log_dir, [settings.api_key], to_stdout=False), storage=storage)
    return TestClient(app), storage


def restore(home: Path, backup: Path, db_path: Path) -> None:
    """README.md "Restore:", step by step. Keep the two in step."""
    # 1. stop the Bridge (the caller closed it)  2. delete bridge.db-wal and bridge.db-shm next to bridge.db
    for leftover in (db_path.with_name(db_path.name + "-wal"), db_path.with_name(db_path.name + "-shm")):
        leftover.unlink(missing_ok=True)
    # 3. copy .env into amika-watch-bridge/, and bridge.db to where BRIDGE_DB_PATH points (default: next to .env)
    shutil.copy2(backup / ".env", home / ".env")
    db_path.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(backup / "bridge.db", db_path)
    # 4. start it (the caller)


@posix_only
@pytest.mark.parametrize("own_db_path", [False, True], ids=["db-next-to-env", "BRIDGE_DB_PATH-elsewhere"])
def test_backup_delete_restore_and_she_still_remembers(tmp_path, own_db_path):
    home = tmp_path / "amika-watch-bridge"
    home.mkdir()
    shutil.copy(BRIDGE / "backup.sh", home / "backup.sh")
    db_path = (tmp_path / "data" / "bridge.db") if own_db_path else (home / "bridge.db")
    env_lines = [f"BRIDGE_API_KEY={KEY}", "BONJOUR=off", f"BRIDGE_DB_PATH={db_path}", "TALK_TIMEOUT_S=2"]
    (home / ".env").write_text("\n".join(env_lines) + "\n", encoding="utf-8")
    auth = {"X-API-Key": KEY}

    # Day 1: the Bridge runs, a conversation happens, a setting is changed.
    client, storage = start(home, tmp_path / "logs")
    assert client.post("/talk", json=TALK, headers=auth).status_code == 200
    assert client.post("/settings", json={"voice_speed": "slow"}, headers=auth).status_code == 200
    before = client.get("/chat/history", headers=auth).json()
    assert [t["text"] for t in before["turns"]][0] == TALK["text"]

    # The weekly backup, taken while the Bridge is still running.
    backups = tmp_path / "backups"
    done = subprocess.run(["sh", str(home / "backup.sh"), str(backups)], cwd=tmp_path, capture_output=True, text=True,
                          timeout=60, env={**os.environ, "HOME": str(tmp_path / "user-home"), "BACKUP_DIR": ""})
    assert done.returncode == 0, done.stderr
    [backup] = [p for p in backups.iterdir() if p.is_dir()]
    storage.close()

    # The disaster: .env and bridge.db are gone (the -wal and -shm with them).
    for lost in (home / ".env", db_path, db_path.with_name(db_path.name + "-wal"), db_path.with_name(db_path.name + "-shm")):
        lost.unlink(missing_ok=True)
    with pytest.raises(ConfigError):  # without .env the Bridge refuses to start (no key)
        load_settings({k: v for k, v in dotenv_values(home / ".env").items() if v is not None})

    restore(home, backup, db_path)

    client, storage = start(home, tmp_path / "logs-after")
    try:
        health = client.get("/health").json()
        assert health["status"] == "ok" and health["openamika"] == "mock"
        assert client.post("/talk", json={**TALK, "text": "What colour was the bike?"}, headers=auth).status_code == 200
        after = client.get("/chat/history", headers=auth).json()["turns"]
        assert after[: len(before["turns"])] == before["turns"]  # the history from before the disaster, unchanged
        assert after[-2]["text"] == "What colour was the bike?"
        assert client.get("/settings", headers=auth).json()["voice_speed"] == "slow"
        assert client.get("/talk").status_code in (401, 405)  # the restored key is the key in force
        assert client.get("/chat/history", headers={"X-API-Key": "x" * 40}).status_code == 401
    finally:
        storage.close()


def test_readme_restore_steps_match_this_test():
    readme = (BRIDGE / "README.md").read_text(encoding="utf-8")
    restore_text = readme[readme.index("Restore:"):].split("\n\n", 1)[0]
    for step in ("stop the Bridge", "bridge.db-wal", "bridge.db-shm", "BRIDGE_DB_PATH", ".env", "start it"):
        assert step in restore_text, step
