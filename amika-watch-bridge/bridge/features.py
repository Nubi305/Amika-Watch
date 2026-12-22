"""Feature modules plug into the app here, so each can be built and tested on its own.

A feature module exposes `register(app: FastAPI, ctx: AppContext) -> None`: it adds its routes (protected ones with
`dependencies=ctx.authed`), registers its tables with `ctx.storage.register(...)`, and may put shared objects in
`ctx.state` for other features. Add the module to FEATURES; order is the order of registration.
Work that needs another feature's shared object, whatever the order, goes in `ctx.state["after_features"]` (a list
of no-argument callables): bridge.app runs them once every feature has registered (heart's bedtime built-in).
"""
from __future__ import annotations

import logging
from contextlib import AbstractAsyncContextManager, asynccontextmanager
from dataclasses import dataclass, field
from datetime import datetime
from typing import Any, Callable

from fastapi import FastAPI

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


def add_lifespan(app: FastAPI, hook: Callable[[FastAPI], AbstractAsyncContextManager[None]]) -> None:
    """Runs `hook(app)` (an async context manager) inside the app's lifespan: start background work on enter, stop
    it on exit. Hooks nest in registration order, so several features can each add one."""
    previous = app.router.lifespan_context

    @asynccontextmanager
    async def chained(app_: FastAPI):
        async with previous(app_) as state:
            async with hook(app_):
                yield state

    app.router.lifespan_context = chained


# Module paths, imported lazily by bridge.app. Example: "bridge.chat_history".
FEATURES: list[str] = [
    "bridge.messages",  # M5: digest feed (mock/live Gmail + Outlook), mute / snooze / done, source status
    # Outside text in a turn marks the conversation for her hands, and her reply is read first (docs/SECURITY.md); before
    # chat_history, which then keeps what was said, and before the tool host, which takes its mark
    "bridge.outside_turns",
    "bridge.chat_history",  # GET /chat/history; records every turn (spec 18.2, 25.3)
    "bridge.openamika_link",  # Server-Timing on /talk and /audio; OpenAmika link at startup and shutdown
    # M6/M7 (settings first: the others read ctx.state["health_opt_in"] / ["bridge_settings"])
    "bridge.user_settings",  # GET/POST /settings
    "bridge.health_context",  # POST /health-context, latest value only, into /talk when opted in
    "bridge.avatar",  # GET /avatar-state
    "bridge.feedback",  # POST /feedback, kept 30 days
    "bridge.data_lifecycle",  # DELETE /data, daily 03:00 purge, backup reminder
    "bridge.hands.routes",  # the Mac tool host: /hands/tools, /hands/call, /hands/answer, /hands/presence, /mcp
    "bridge.gpu_guard",  # bridge-ops: heavy routes wait while the GPU is too hot or full (spec 17.4); inside LAN-only
    "bridge.ops",  # GET /debug, LAN-only guard, file permissions, API key reload
    "bridge.discovery",  # Bonjour _amika._tcp
    "bridge.ideas",  # Quick Idea (#17): POST/GET /ideas, 30-day retention
    # v1.5 approvals and helper jobs (docs/V15_DESIGN.md sections 2, 3)
    "bridge.openamika_tools", "bridge.approvals", "bridge.jobs",
    "bridge.diagnostics",  # Amika Lab reports (docs/LAB.md)
    "bridge.pairing",  # v1.5: GET /pair (QR, this PC only), POST /pair/verify
    "bridge.hourly_voice",  # POST /hourly/clip (docs/HOURLY.md)
]
# Lite Amika (docs/LITE.md): the short persona summary the iPhone caches for its on-device fallback.
FEATURES.append("bridge.persona_cache")
FEATURES.append("bridge.lite_history")  # POST /chat/history: lite turns join M4's history (docs/LITE.md)
FEATURES.append("bridge.phone_brain")  # POST /brain/recall, /brain/turns, /brain/screen (docs/PHONE_BRAIN.md)
# bridge-ops (docs/briefs/bridge-ops.md): OpenAmika crash watch, version pin, GET /export
FEATURES.extend(["bridge.openamika_watch", "bridge.version_check", "bridge.export"])
FEATURES.append("bridge.crisis")  # D-31 crisis care: the guard beside each turn, `care` on /talk and /audio (docs/CRISIS.md)
FEATURES.append("bridge.live2d")  # D-28: optional Live2D switch, model + runtime read from the user's own OpenAmika
FEATURES.append("bridge.art_pack")  # Amika's art from the PC: the CI-built apps download the private pack (docs/ALIVE.md)
FEATURES.append("bridge.watchdog")  # installer: exit when the event loop stalls, so the supervisor restarts it
# v1.5 alerts and scheduled tasks (docs/V15_DESIGN.md sections 5, 6): alerts first, the scheduler delivers through it.
FEATURES.append("bridge.alerts")  # GET /alerts, POST /alerts/focus, /alerts/test, GET /alerts/channels; Bark, APNs stub
FEATURES.append("bridge.scheduler")  # /scheduled-tasks CRUD, cron runner via her inject, built-in daily summary
FEATURES.append("bridge.moments")  # heart & rituals: POST /moments/claim, GET /moments/morning (docs/MOMENTS.md)
FEATURES.append("bridge.streaming")  # v1.5: POST /talk/stream, /audio/stream (SSE, her voice per sentence), /talk/stop
FEATURES.append("bridge.look_turn")  # POST /look/stream: a Look as her turn (docs/LOOK.md); after bridge.streaming
FEATURES.append("bridge.live_dialog")  # v1.5: WS /live, live voice relayed to OpenAmika's /ws/dialog, Smart Turn end of turn
FEATURES.append("bridge.fallback_voice")  # Amika Studio (docs/STUDIO.md): her voice on the CPU when her voice server is down
FEATURES.append("bridge.model_files")  # GET /models/manifest, /models/files/{sha256}: Lite voice + VAD, pinned (docs/LITE.md)
FEATURES.append("bridge.day_context")  # calendar, weather, home in her context (docs/CONTEXT.md, D-36..D-38)
# Our Story (docs/STORY.md): the nightly journal, then its optional postcard (COMFYUI_URL, off by default).
FEATURES.append("bridge.journal")
FEATURES.append("bridge.postcard")
FEATURES.append("bridge.presence")  # GET /presence/clips, /presence/clip/{id}: her acknowledgments (docs/PRESENCE.md)
FEATURES.append("bridge.eyes.routes")  # web-eyes: search, pages, sites, news on the Mac tool host and /talk (docs/WEB_EYES.md)
FEATURES.append("bridge.hardening")  # red team (docs/SECURITY.md): body cap, no browser requests; outermost of the features
