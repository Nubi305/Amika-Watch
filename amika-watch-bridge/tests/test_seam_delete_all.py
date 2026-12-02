"""Seam: Delete All (bridge/data_lifecycle.py) and every feature that keeps something, whichever branch it came from.

A feature registers its table with ctx.storage (a StoreSpec with a wipe); Delete All runs every registered wipe. The
existing tests fill the stores their authors knew (tests/test_redteam_lifecycle.py fill_every_store). This one does not
depend on knowing them: it goes through every table the real app created in bridge.db, puts a marked row in each, and
after DELETE /data no table may still hold the mark. A table a later branch added without a wipe fails here.
"""
from __future__ import annotations

import sqlite3

import pytest

from bridge.storage import Storage

MARK = "SEAM-MARK-0451"


def tables(storage: Storage) -> list[str]:
    return [r[0] for r in storage.query("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'")]


def marked_row(storage: Storage, table: str) -> tuple[str, list]:
    """An INSERT that fills every column of `table`: the mark in text columns, 1 in numbers."""
    columns = storage.query(f'PRAGMA table_info("{table}")')
    names, values = [], []
    for column in columns:
        kind = (column["type"] or "").upper()
        if column["pk"] and "INT" in kind:
            continue  # rowid alias: SQLite numbers it
        names.append(column["name"])
        values.append(1 if any(k in kind for k in ("INT", "REAL", "NUM", "BOOL")) else MARK)
    marks = ", ".join("?" for _ in names)
    quoted = ", ".join('"' + n + '"' for n in names)
    return f'INSERT OR REPLACE INTO "{table}" ({quoted}) VALUES ({marks})', values


def holding_the_mark(storage: Storage) -> list[str]:
    return [t for t in tables(storage) if any(MARK in repr(tuple(row)) for row in storage.query(f'SELECT * FROM "{t}"'))]


@pytest.fixture
def db_client(make_client, tmp_path):
    storage = Storage(tmp_path / "data" / "bridge.db")
    return make_client(storage=storage), storage


def test_delete_all_empties_every_table_the_app_created(db_client, auth):
    client, storage = db_client
    client.get("/health")  # the app is built; every feature has registered
    created = tables(storage)
    assert len(created) >= 10, created  # the probe sees the features' tables
    skipped = []
    for table in created:
        sql, values = marked_row(storage, table)
        try:
            storage.execute(sql, values)
        except sqlite3.Error as exc:  # a CHECK the made-up row cannot satisfy: named, never silently passed
            skipped.append(f"{table}: {exc}")
    assert skipped == [], skipped
    marked = holding_the_mark(storage)
    numbers_only = sorted(set(created) - set(marked))  # no text column to carry the mark: must simply be empty after
    assert len(marked) >= 10 and all(storage.query(f'SELECT COUNT(*) FROM "{t}"')[0][0] == 1 for t in numbers_only)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200 and r.json()["deleted"] is True, r.text
    assert holding_the_mark(storage) == [], "Delete All left rows in these tables"
    assert [t for t in numbers_only if storage.query(f'SELECT COUNT(*) FROM "{t}"')[0][0]] == []


def test_delete_all_forgets_what_he_heard_of_a_cut_reply(make_client, settings, auth):
    """Streaming (bridge/streaming.py, bridge/openamika_live.py) keeps what he had heard of a reply he cut off, in
    RAM, until /talk/stop or the hang-up writes it to the chat history. Delete All must not leave her words there."""
    import logging

    from bridge.openamika_live import LiveOpenAmika

    brain = LiveOpenAmika.from_settings(settings, logging.getLogger("test.seam"))
    client = make_client(openamika=brain)
    brain.last_cut = {"s-1": f"Once upon a time {MARK}"}
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200 and r.json()["deleted"] is True, r.text
    assert brain.last_cut == {}, "her cut reply is still in the Bridge's memory after Delete All"
