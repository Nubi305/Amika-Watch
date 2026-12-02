"""Feature modules plug into the app here, so each can be built and tested on its own.

A feature module exposes `register(app: FastAPI, ctx: AppContext) -> None`: it adds its routes (protected ones with
`dependencies=ctx.authed`), registers its tables with `ctx.storage.register(...)`, and may put shared objects in
`ctx.state` for other features. Add the module to FEATURES; order is the order of registration.
"""
from __future__ import annotations

import logging
from dataclasses import dataclass, field
from datetime import datetime
from typing import Any, Callable

from .config import Settings
from .storage import Storage


@dataclass
class AppContext:
    settings: Settings
    logger: logging.Logger
    storage: Storage
    now: Callable[[], datetime]
    authed: list  # FastAPI dependencies list that enforces X-API-Key
    openamika: Any
    describer: Any
    # Shared, typed by convention: "health" (latest health context), "bridge_settings", "inbox", ...
    state: dict[str, Any] = field(default_factory=dict)


# Module paths, imported lazily by bridge.app. Example: "bridge.chat_history".
FEATURES: list[str] = []
# Lite Amika (docs/LITE.md): the short persona summary the iPhone caches for its on-device fallback.
FEATURES.append("bridge.persona_cache")
