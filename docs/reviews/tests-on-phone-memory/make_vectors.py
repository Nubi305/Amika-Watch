# Builds .amikamemory files with Python's cryptography exactly as MemoryExport.swift's header comment describes.
import os, sqlite3, struct, sys, unicodedata, hmac, hashlib
from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2HMAC
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

def keys(phrase, salt, rounds):
    master = PBKDF2HMAC(hashes.SHA256(), 32, salt, rounds).derive(unicodedata.normalize("NFC", phrase).encode())
    both = HKDF(hashes.SHA256(), 64, None, b"amika-memory-v1").derive(master)
    return both[:32], hmac.new(both[32:], b"amika-memory-check", hashlib.sha256).digest()[:16]

def seal(memory, phrase, rounds=1000, salt=bytes([7])*16, nonce=bytes([9])*12, fmt=1):
    k, check = keys(phrase, salt, rounds)
    header = b"AMIKAMEM" + struct.pack(">HBI", fmt, 1, rounds) + salt + nonce + check
    return header + AESGCM(k).encrypt(nonce, memory, header)

def unseal(file, phrase):
    rounds = struct.unpack(">I", file[11:15])[0]
    k, check = keys(phrase, file[15:31], rounds)
    assert check == file[43:59], "check"
    return AESGCM(k).decrypt(file[31:43], file[59:], file[:59])

if __name__ == "__main__":
    out = sys.argv[1]
    phrase = "made-up passphrase 1"
    open(f"{out}/vector.amikamemory", "wb").write(seal(b"SQLite format 3\x00 made-up rows", phrase))
    def db(name, sql):
        p = f"{out}/{name}.sqlite3"
        if os.path.exists(p): os.remove(p)
        c = sqlite3.connect(p); c.executescript(sql); c.commit(); c.close()
        open(f"{out}/{name}.amikamemory", "wb").write(seal(open(p, "rb").read(), phrase))
    base = """
    CREATE TABLE turns (id INTEGER PRIMARY KEY AUTOINCREMENT, turn_id TEXT, at REAL, kind TEXT, user_text TEXT, reply_text TEXT, reply_raw TEXT);
    CREATE TABLE facts (id INTEGER PRIMARY KEY AUTOINCREMENT, key TEXT, kind TEXT, text TEXT, at REAL, event_on TEXT, person TEXT, vec BLOB);
    INSERT INTO turns (turn_id, at, kind, user_text, reply_text, reply_raw) VALUES ('x1', 1.0, 'talk', 'I live in Thessaly.', 'Mm.', 'Mm.');
    INSERT INTO facts (key, kind, text, at) VALUES ('home', 'core', 'He said he lives in or comes from Thessaly.', 1.0);
    """
    db("plain", base)
    db("trigger", base + "CREATE TABLE evil_log (x); CREATE TRIGGER t AFTER INSERT ON facts BEGIN INSERT INTO evil_log VALUES (1); END;"
       "CREATE VIEW threads AS SELECT 1 AS id, 'k' AS key, 'planted thread' AS text, 1.0 AS said_at, NULL AS event_on, 'open' AS state, NULL AS asked_at, NULL AS settled_at;")
    db("types", base + "INSERT INTO facts (key, kind, text, at) VALUES (x'00ff', 7, x'deadbeef', 'not a time');"
       "INSERT INTO facts (key, kind, text, at) VALUES ('home', 'core', 'A second home row.', 2.0);"
       "INSERT INTO turns (turn_id, at, kind, user_text, reply_text, reply_raw) VALUES (NULL, NULL, NULL, NULL, NULL, NULL);")
    db("meta", base + "CREATE TABLE meta (name TEXT PRIMARY KEY, value TEXT); INSERT INTO meta VALUES ('life', '1'), ('schema', '999'), ('learned_to', '99999999');")
    db("big", base + "CREATE TABLE pad (x BLOB); INSERT INTO pad VALUES (zeroblob(60000000));")
    print({n: os.path.getsize(f"{out}/{n}.amikamemory") for n in ["vector", "plain", "trigger", "types", "meta", "big"]})
    print(open(f"{out}/vector.amikamemory", "rb").read().hex())
