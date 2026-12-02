"""The operations files (spec 17.3, 21.2): backup.sh is run for real in a temp folder; the plist is parsed; the Windows
batch files cannot run here (Linux), so only their key lines are checked (their behaviour on Windows: not measured)."""
import fnmatch
import os
import plistlib
import re
import shutil
import sqlite3
import stat
import subprocess
import sys
from pathlib import Path

import pytest

BRIDGE = Path(__file__).resolve().parent.parent
posix_only = pytest.mark.skipif(sys.platform == "win32" or shutil.which("sh") is None, reason="needs a POSIX shell")


@pytest.fixture
def bridge_dir(tmp_path):
    """A Bridge folder with a .env and a bridge.db in WAL mode whose last rows are still only in the -wal file."""
    home = tmp_path / "bridge"
    home.mkdir()
    shutil.copy(BRIDGE / "backup.sh", home / "backup.sh")
    (home / ".env").write_text("BRIDGE_API_KEY=" + "k" * 40 + "\n", encoding="utf-8")
    conn = sqlite3.connect(home / "bridge.db")
    conn.execute("PRAGMA journal_mode=WAL")
    conn.execute("PRAGMA wal_autocheckpoint=0")
    conn.execute("CREATE TABLE feedback (said TEXT)")
    conn.executemany("INSERT INTO feedback VALUES (?)", [("one",), ("two",), ("three",)])
    conn.commit()
    yield home  # the connection stays open, as the running Bridge's would, so the rows stay in bridge.db-wal
    conn.close()


def run_backup(home, *args, **env):
    full_env = {**os.environ, "HOME": str(home.parent / "user-home"), "BACKUP_DIR": "", **env}
    return subprocess.run(["sh", str(home / "backup.sh"), *args], cwd=home.parent, env=full_env, capture_output=True,
                          text=True, timeout=60)


def backups(root):
    return sorted(p for p in root.iterdir() if p.is_dir())


@posix_only
def test_backup_copies_env_and_a_consistent_db_owner_only(bridge_dir, tmp_path):
    assert (bridge_dir / "bridge.db-wal").stat().st_size > 0  # the rows are not in bridge.db itself yet
    result = run_backup(bridge_dir, str(tmp_path / "out"))
    assert result.returncode == 0, result.stderr
    (folder,) = backups(tmp_path / "out")
    assert len(folder.name) == 15 and folder.name[8] == "-"  # YYYYmmdd-HHMMSS
    assert (folder / ".env").read_text() == (bridge_dir / ".env").read_text()
    copy = sqlite3.connect(folder / "bridge.db")
    assert [r[0] for r in copy.execute("SELECT said FROM feedback")] == ["one", "two", "three"]
    copy.close()
    assert stat.S_IMODE(folder.stat().st_mode) == 0o700
    assert stat.S_IMODE((folder / ".env").stat().st_mode) == 0o600
    assert stat.S_IMODE((folder / "bridge.db").stat().st_mode) == 0o600
    assert "Backed up to" in result.stdout and ".env bridge.db" in result.stdout


@posix_only
def test_destination_from_env_file_and_default(bridge_dir, tmp_path):
    with open(bridge_dir / ".env", "a", encoding="utf-8") as env:
        env.write(f'BACKUP_DIR="{tmp_path / "from-env"}"\r\n')
    assert run_backup(bridge_dir).returncode == 0
    assert len(backups(tmp_path / "from-env")) == 1
    (bridge_dir / ".env").write_text("BRIDGE_API_KEY=" + "k" * 40 + "\n")
    assert run_backup(bridge_dir).returncode == 0
    assert len(backups(tmp_path / "user-home" / "AmikaBackups")) == 1


@posix_only
def test_old_backups_beyond_keep_are_removed(bridge_dir, tmp_path):
    out = tmp_path / "out"
    out.mkdir()
    for name in ("20250101-000000", "20250102-000000", "20250103-000000", "keep-me"):
        (out / name).mkdir()
    result = run_backup(bridge_dir, str(out), KEEP="2")
    assert result.returncode == 0, result.stderr
    names = [p.name for p in backups(out)]
    assert "20250103-000000" in names and "keep-me" in names and len(names) == 3
    assert "20250101-000000" not in names and "20250102-000000" not in names
    run_backup(bridge_dir, str(out), KEEP="0")
    assert len(backups(out)) == 4


@posix_only
def test_an_existing_destination_keeps_its_permissions(bridge_dir, tmp_path):
    out = tmp_path / "shared"
    out.mkdir()
    os.chmod(out, 0o755)
    assert run_backup(bridge_dir, str(out)).returncode == 0
    assert stat.S_IMODE(out.stat().st_mode) == 0o755
    made = tmp_path / "new" / "deep"
    assert run_backup(bridge_dir, str(made)).returncode == 0
    assert stat.S_IMODE(made.stat().st_mode) == 0o700


@posix_only
def test_two_backups_in_the_same_second_do_not_overwrite(bridge_dir, tmp_path):
    # A `date` stuck on one second, so every run collides with the one before (a real clock may tick between runs).
    fake_bin = tmp_path / "bin"
    fake_bin.mkdir()
    (fake_bin / "date").write_text("#!/bin/sh\necho 20261202-030000\n")
    (fake_bin / "date").chmod(0o755)
    path = f"{fake_bin}{os.pathsep}{os.environ.get('PATH', '')}"
    for run in range(3):
        (bridge_dir / ".env").write_text(f"BRIDGE_API_KEY={'k' * 40}\nRUN={run}\n", encoding="utf-8")
        assert run_backup(bridge_dir, str(tmp_path / "out"), PATH=path).returncode == 0
    names = [p.name for p in backups(tmp_path / "out")]
    assert names == ["20261202-030000", "20261202-030000-1", "20261202-030000-2"]
    assert [(tmp_path / "out" / n / ".env").read_text().splitlines()[-1] for n in names] == ["RUN=0", "RUN=1", "RUN=2"]


@posix_only
def test_openamika_memory_is_copied_when_asked(bridge_dir, tmp_path):
    amika = tmp_path / "OpenAmika"
    (amika / "memory_f" / "live").mkdir(parents=True)
    (amika / "memory_f" / "live" / "evidence.db").write_text("memories")
    (amika / "brain" / "memories").mkdir(parents=True)
    (amika / "brain" / "memories" / "conversations.json").write_text("[]")
    result = run_backup(bridge_dir, str(tmp_path / "out"), OPENAMIKA_DIR=str(amika))
    assert result.returncode == 0, result.stderr
    (folder,) = backups(tmp_path / "out")
    assert (folder / "openamika" / "memory_f" / "live" / "evidence.db").read_text() == "memories"
    assert (folder / "openamika" / "brain" / "memories" / "conversations.json").exists()


@posix_only
def test_nothing_to_back_up_is_an_error(tmp_path):
    home = tmp_path / "empty"
    home.mkdir()
    shutil.copy(BRIDGE / "backup.sh", home / "backup.sh")
    result = run_backup(home, str(tmp_path / "out"))
    assert result.returncode == 1 and "Nothing to back up" in result.stderr
    assert not (tmp_path / "out").exists()


def test_backup_sh_is_executable_in_the_repo():
    assert os.access(BRIDGE / "backup.sh", os.X_OK) or sys.platform == "win32"


def test_launchd_plist_template_is_valid_and_keeps_the_bridge_alive():
    text = (BRIDGE / "com.amika.bridge.plist").read_text(encoding="utf-8")
    assert "__BRIDGE_DIR__" in text and "__HOME__" in text
    plist = plistlib.loads(text.replace("__BRIDGE_DIR__", "/Users/me/amika-watch-bridge").replace("__HOME__", "/Users/me").encode())
    assert plist["Label"] == "com.amika.bridge" and plist["RunAtLoad"] is True and plist["KeepAlive"] is True
    assert plist["ProgramArguments"] == ["/Users/me/amika-watch-bridge/.venv/bin/python", "main.py"]
    assert plist["WorkingDirectory"] == "/Users/me/amika-watch-bridge"
    assert plist["StandardOutPath"].startswith("/Users/me/Library/Logs/AmikaBridge/")


def test_windows_scripts_have_their_key_steps():
    start = (BRIDGE / "start-bridge.bat").read_text(encoding="utf-8")
    assert '"%PY%" main.py' in start  # main.py: port check + BRIDGE_PORT, not a hard-coded 8000
    assert '"%CODE%"=="2"' in start and "TRIES" in start and "geq 5" in start  # no endless restart loop
    backup = (BRIDGE / "backup.bat").read_text(encoding="utf-8")
    assert "icacls" in backup and "/inheritance:r" in backup  # owner-only backup folder (threat 6)
    assert "src.backup(dst)" in backup and ".env" in backup  # SQLite online backup, like backup.sh
    assert "BACKUP_DIR" in backup and "AmikaBackups" in backup and "KEEP" in backup
    attributes = (BRIDGE / ".gitattributes").read_text(encoding="utf-8")
    assert "*.bat text eol=crlf" in attributes and "*.sh text eol=lf" in attributes


@pytest.mark.parametrize("script", ["backup.bat", "start-bridge.bat"])
def test_windows_scripts_echo_no_path_inside_a_block(script):
    # cmd expands a ( ... ) block before running it: a ")" in a path (C:\Program Files (x86)\...) would end it early.
    depth = 0
    for line in (BRIDGE / script).read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if depth > 0 and re.match(r"(?i)echo\b", stripped):
            assert not re.search(r"%(HERE|DEST|DEST_ROOT|DB|ENV_FILE|OPENAMIKA_DIR|CD|PY|USERPROFILE)%", stripped), line
        depth += stripped.endswith("(") - stripped.startswith(")")
    assert depth == 0


def test_the_database_its_wal_and_the_env_are_git_ignored():
    # bridge.db-wal holds recent rows (messages, feedback) until a checkpoint: it must never be committed.
    patterns = [line.strip() for line in (BRIDGE / ".gitignore").read_text(encoding="utf-8").splitlines()
                if line.strip() and not line.startswith("#")]
    for name in ("bridge.db", "bridge.db-wal", "bridge.db-shm", "bridge.db-journal", ".env"):
        assert any(fnmatch.fnmatch(name, pattern) for pattern in patterns), name
