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
from datetime import datetime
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
    # bridge-ops: OpenAmika watch, GPU guard, version pin (numbers, short hashes, fixed words)
    "component", "attempt", "delay_s", "returncode", "down_s", "version", "pinned", "fingerprint", "temp_c", "vram_pct",
    # Mac guard and sleep/wake (D-52): fixed words and small numbers
    "pressure", "speed_limit", "thermal_warning", "asleep_s",
    # v1.5 alerts and scheduled tasks: ids, kinds and per-channel statuses ("sent", "unreachable"), never text
    "alert_id", "task_id", "channel_status",
    "first_audio_ms",  # v1.5 streaming: request arrival to her first sentence with voice going out
})
# Crisis care (bridge/crisis.py) logs the guard's health only ("status", "error_kind"): no new field, on purpose.

# Spec 21.1: every line names the part of the Bridge it comes from (talk / digest / look / health / ...).
_PATH_COMPONENTS = {"/talk": "talk", "/audio": "talk", "/hourly-digest": "digest", "/reply": "digest", "/digest": "digest",
                    "/look": "look", "/health": "health", "/debug": "health", "/export": "export", "/data": "data",
                    "/settings": "settings", "/chat": "chat", "/ideas": "ideas", "/feedback": "feedback",
                    "/approvals": "approvals", "/jobs": "jobs", "/pair": "pairing", "/persona": "persona",
                    "/hourly": "hourly", "/diagnostics": "lab", "/mail": "digest", "/avatar-state": "avatar",
                    "/health-context": "health_context", "/eyes": "eyes"}
_EVENT_COMPONENTS = {"talk": "talk", "talk_fallback": "talk", "look": "look", "digest": "digest", "reply": "digest",
                     "startup": "openamika", "shutdown": "openamika", "persona_summary": "persona",
                     "purge": "data", "backup": "data", "auth_failed": "auth", "lan_only_refused": "auth", "reminder": "talk",
                     "eyes": "eyes"}


def component_for(message: str, fields: dict) -> str:
    """The `component` of a log line: the caller's, else from the request path, else from the event's name."""
    if fields.get("component"):
        return str(fields["component"])
    path = str(fields.get("path") or "")
    if message == "request" and path:
        best = max((p for p in _PATH_COMPONENTS if path == p or path.startswith(p + "/") or path.startswith(p + "?")),
                   key=len, default=None)
        return _PATH_COMPONENTS[best] if best else "http"
    event = str(fields.get("event") or "")
    if event in _EVENT_COMPONENTS:
        return _EVENT_COMPONENTS[event]
    for prefix in ("openamika", "gpu", "digest", "mail", "approval", "job", "pair", "hourly", "export", "key"):
        if event.startswith(prefix):
            return prefix
    return "bridge"


def iso_timestamp(created: float) -> str:
    """ISO 8601 with the PC's UTC offset (spec 21.1), e.g. 2026-12-01T15:00:00-05:00."""
    return datetime.fromtimestamp(created).astimezone().isoformat(timespec="seconds")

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
            "ts": iso_timestamp(record.created),
            "level": record.levelname,
            "component": component_for(record.getMessage(), fields),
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
