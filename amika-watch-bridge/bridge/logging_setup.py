"""JSON logs with no PII (spec 16.12, 17.3, 25.5).

Only whitelisted fields are ever written: a message body, snippet, photo, audio, token, key or health value
cannot reach the log by accident, because anything not on the list is dropped.
"""
from __future__ import annotations

import hashlib
import json
import logging
import re
import secrets
import sys
import time
from logging.handlers import RotatingFileHandler
from pathlib import Path

LOGGER_NAME = "amika.bridge"
MAX_BYTES = 10 * 1024 * 1024
BACKUP_COUNT = 2  # bridge.log, bridge.log.1, bridge.log.2 (spec 17.3)

ALLOWED_FIELDS = frozenset({
    "event", "method", "path", "status", "duration_ms", "ip_hash", "thread_id", "digest_id", "session_id",
    "source", "photo_deleted", "openamika", "error_kind", "count", "items", "blocked_for_s", "mode",
    "retry_after_s", "llm_calls", "requests",  # M5 triage: numbers only
    "turn_id", "stt_ms", "brain_ms", "tts_ms",
    # M6/M7 operations: names and numbers only (store names, setting names, a file's base name, ages, a port).
    "store_counts", "stores", "changed", "age_days", "port", "file", "file_mode", "keys",
    # v1.5 approvals and jobs (ids are random tokens, never content)
    "decision", "action", "approval_id",
    # v1.5 alerts and scheduled tasks: ids, kinds and per-channel statuses ("sent", "unreachable"), never text
    "alert_id", "task_id", "channel_status",
})
# Crisis care (bridge/crisis.py) logs the guard's health only ("status", "error_kind"): no new field, on purpose.

# Paths whose tail names private things (the art pack's targets and file names): logged as the route template only.
REDACTED_PATH_PREFIXES = ("/art/file/",)


def log_path(path):
    """A request path as it may be logged: the art pack's file routes lose their target and file name, however the
    path is spelled (doubled or trailing slashes, upper case)."""
    if isinstance(path, str):
        squeezed = re.sub(r"/+", "/", path)
        for prefix in REDACTED_PATH_PREFIXES:
            if squeezed.lower().startswith(prefix):
                return prefix + "{target}/{name}"
    return path


# A per-process salt: the same IP hashes the same within one run (to spot a brute force), not across runs.
_IP_SALT = secrets.token_bytes(16)


def hash_ip(ip: str | None) -> str:
    return hashlib.sha256(_IP_SALT + (ip or "?").encode()).hexdigest()[:12]


class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        fields = getattr(record, "fields", {}) or {}
        entry = {
            "ts": time.strftime("%Y-%m-%dT%H:%M:%S", time.localtime(record.created)),
            "level": record.levelname,
            "msg": record.getMessage(),
        }
        entry.update({k: (log_path(v) if k == "path" else v) for k, v in fields.items() if k in ALLOWED_FIELDS})
        return json.dumps(entry, ensure_ascii=False)


class SecretFilter(logging.Filter):
    """Belt and braces: if a secret string ever lands in a message, it is replaced."""

    def __init__(self, secrets_: list[str]):
        super().__init__()
        self.secrets = [s for s in secrets_ if s]

    def filter(self, record: logging.LogRecord) -> bool:
        message = record.getMessage()
        for secret in self.secrets:
            if secret in message:
                message = message.replace(secret, "<redacted>")
        record.msg, record.args = message, ()
        return True


def setup_logging(log_dir: Path | None, secrets_: list[str], to_stdout: bool = True) -> logging.Logger:
    logger = logging.getLogger(LOGGER_NAME)
    for handler in list(logger.handlers):
        logger.removeHandler(handler)
        handler.close()
    for f in list(logger.filters):
        logger.removeFilter(f)
    logger.setLevel(logging.INFO)
    logger.propagate = False
    logger.addFilter(SecretFilter(secrets_))
    formatter = JsonFormatter()
    if log_dir is not None:
        log_dir.mkdir(parents=True, exist_ok=True)
        file_handler = RotatingFileHandler(log_dir / "bridge.log", maxBytes=MAX_BYTES, backupCount=BACKUP_COUNT, encoding="utf-8")
        file_handler.setFormatter(formatter)
        logger.addHandler(file_handler)
    if to_stdout:
        stream = logging.StreamHandler(sys.stdout)
        stream.setFormatter(formatter)
        logger.addHandler(stream)
    return logger


def log_event(logger: logging.Logger, message: str, level: int = logging.INFO, **fields: object) -> None:
    logger.log(level, message, extra={"fields": fields})
