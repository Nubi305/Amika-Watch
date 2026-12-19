"""Made-up stand-ins for the Mac's tool host tests: a fake chat.db and Contacts database, a fake command runner.
Every name, number and message here is invented."""
from __future__ import annotations

import sqlite3
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import Callable, Optional

from bridge.hands import Ran

APPLE_EPOCH = datetime(2001, 1, 1, tzinfo=timezone.utc)


def apple_ns(when: datetime) -> int:
    return int((when - APPLE_EPOCH).total_seconds() * 1e9)


def attributed(text: str) -> bytes:
    """An attributedBody as Messages writes it (typedstream), enough of it for decode_body."""
    raw = text.encode("utf-8")
    n = len(raw)
    if n < 0x80:
        size = bytes([n])
    elif n < 0x10000:
        size = b"\x81" + n.to_bytes(2, "little")
    else:
        size = b"\x82" + n.to_bytes(3, "little")
    return (b"\x04\x0bstreamtyped\x81\xe8\x03\x84\x01@\x84\x84\x84\x12NSAttributedString\x00\x84\x84\x08NSObject"
            b"\x00\x85\x92\x84\x84\x84\x08NSString\x01\x94\x84\x01+" + size + raw +
            b"\x86\x84\x02iI\x01\x05\x92\x84\x84\x84\x0cNSDictionary\x00")


def make_chat_db(path: Path, chats: list[dict]) -> Path:
    """chats: [{"handle": "+15550100", "display": None, "messages": [(datetime, from_me, text, as_body, read)]}]"""
    con = sqlite3.connect(path)
    con.executescript("""
        create table handle (ROWID integer primary key, id text);
        create table chat (ROWID integer primary key, chat_identifier text, display_name text);
        create table message (ROWID integer primary key, guid text, text text, attributedBody blob, handle_id integer,
                              date integer, is_from_me integer, is_read integer);
        create table chat_message_join (chat_id integer, message_id integer);
        create table chat_handle_join (chat_id integer, handle_id integer);""")
    for c in chats:
        hid = con.execute("insert into handle (id) values (?)", (c["handle"],)).lastrowid
        cid = con.execute("insert into chat (chat_identifier, display_name) values (?, ?)",
                          (c["handle"], c.get("display"))).lastrowid
        con.execute("insert into chat_handle_join values (?, ?)", (cid, hid))
        for when, mine, text, as_body, read in c["messages"]:
            mid = con.execute(
                "insert into message (guid, text, attributedBody, handle_id, date, is_from_me, is_read) values (?,?,?,?,?,?,?)",
                (f"g{when.timestamp()}", None if as_body else text, attributed(text) if as_body else None, hid,
                 apple_ns(when), int(mine), int(read))).lastrowid
            con.execute("insert into chat_message_join values (?, ?)", (cid, mid))
    con.commit()
    con.close()
    return path


def make_contacts_db(path: Path, people: list[tuple[str, str, list[str], list[str]]]) -> Path:
    """people: [(first, last, phones, emails)]"""
    con = sqlite3.connect(path)
    con.executescript("""
        create table ZABCDRECORD (Z_PK integer primary key, ZFIRSTNAME text, ZLASTNAME text, ZNICKNAME text,
                                  ZORGANIZATION text);
        create table ZABCDPHONENUMBER (ZOWNER integer, ZFULLNUMBER text);
        create table ZABCDEMAILADDRESS (ZOWNER integer, ZADDRESS text);""")
    for first, last, phones, mails in people:
        pk = con.execute("insert into ZABCDRECORD (ZFIRSTNAME, ZLASTNAME) values (?, ?)", (first, last)).lastrowid
        con.executemany("insert into ZABCDPHONENUMBER values (?, ?)", [(pk, p) for p in phones])
        con.executemany("insert into ZABCDEMAILADDRESS values (?, ?)", [(pk, m) for m in mails])
    con.commit()
    con.close()
    return path


@dataclass
class FakeRunner:
    """Answers each argv by the first rule whose key is in it; records every call (argv, input)."""
    rules: list[tuple[str, Callable[[list[str]], Ran]]] = field(default_factory=list)
    calls: list[tuple[list[str], Optional[str]]] = field(default_factory=list)

    def on(self, key: str, answer) -> "FakeRunner":
        self.rules.append((key, answer if callable(answer) else (lambda argv, a=answer: a)))
        return self

    def __call__(self, argv, *, input=None, timeout=30.0):
        argv = list(argv)
        self.calls.append((argv, input))
        joined = " ".join(argv)
        for key, answer in self.rules:
            if key in joined:
                return answer(argv)
        return Ran(127, "", f"{argv[0]} not found")


class FakeProcess:
    def __init__(self, out: Optional[Path] = None, code=None):
        self.out, self.code, self.stdin_got = out, code, b""
        self.stdin = self

    def poll(self):
        return self.code

    def write(self, data):
        self.stdin_got += data

    def flush(self):
        pass

    def close(self):
        if self.out is not None:
            self.out.write_bytes(b"made-up audio")
        self.code = 0

    def wait(self, timeout=None):
        return self.code

    def kill(self):
        self.code = -9
