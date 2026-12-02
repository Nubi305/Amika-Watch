"""POST /health-context: the Watch's latest health values (spec 4.8, 5.2, 17.8), for her talk context.

Spec 20.2: the Bridge keeps the last value only, never a history, and Delete All clears it. It lives in RAM only (never
in bridge.db), and is never logged. It reaches OpenAmika's prompt only while the user has Health Context on
(`ctx.state["health_opt_in"]`, set by bridge/user_settings.py); turning it off forgets the value at once. A value
older than MAX_AGE is not used: "your heart rate is up" an hour later would be wrong.
"""
from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta

from fastapi import FastAPI
from fastapi.responses import JSONResponse

from .features import AppContext
from .logging_setup import log_event
from .schemas import HealthContextRequest, HealthContextResponse, TalkContext
from .storage import StoreSpec

# The Watch sends every 5 minutes while Health Context is on (spec 4.8): three missed updates and it is stale.
MAX_AGE = timedelta(minutes=15)


@dataclass(frozen=True)
class HealthReading:
    heart_rate: int | None
    steps_today: int | None
    workout_active: bool
    workout_type: str | None
    received_at: datetime


class LatestHealth:
    def __init__(self, ctx: AppContext):
        self.ctx = ctx
        self.reading: HealthReading | None = None

    def forget(self) -> int:
        had = self.reading is not None
        self.reading = None
        return int(had)

    def purge(self, now: datetime) -> int:
        """The daily purge: a stale value is not kept."""
        return self.forget() if self.reading is not None and now - self.reading.received_at > MAX_AGE else 0

    def fresh(self, now: datetime) -> HealthReading | None:
        if self.reading is None or now - self.reading.received_at > MAX_AGE:
            return None
        return self.reading

    def age_s(self, now: datetime) -> int | None:
        return None if self.reading is None else max(0, int((now - self.reading.received_at).total_seconds()))

    def enrich(self, context: TalkContext) -> TalkContext:
        """/talk hook: fills the health fields from the latest reading when the request carries none of its own.
        The request's own values win (they are fresher); the two are never mixed."""
        if not self.ctx.state.get("health_opt_in"):
            return context
        if context.heart_rate is not None or context.steps_today is not None or context.workout_active:
            return context
        reading = self.fresh(self.ctx.now())
        if reading is None:
            return context
        return context.model_copy(update={"heart_rate": reading.heart_rate, "steps_today": reading.steps_today,
                                          "workout_active": reading.workout_active, "workout_type": reading.workout_type})


def register(app: FastAPI, ctx: AppContext) -> None:
    latest = LatestHealth(ctx)
    ctx.state["health_latest"] = latest
    ctx.state.setdefault("talk_context_hooks", []).append(latest.enrich)
    ctx.state.setdefault("health_opt_out_hooks", []).append(latest.forget)
    # RAM only, but registered like a table so the daily purge and Delete All reach it.
    ctx.storage.register(StoreSpec("health_context", "", purge=lambda conn, now: latest.purge(now),
                                   wipe=lambda conn: latest.forget(), count=lambda conn: int(latest.reading is not None)))

    @app.post("/health-context", response_model=HealthContextResponse, dependencies=ctx.authed)
    async def health_context(body: HealthContextRequest):
        if not ctx.state.get("health_opt_in"):
            # The iPhone thinks Health Context is on, the Bridge does not: it should POST /settings again.
            log_event(ctx.logger, "health context refused (off)", event="health_context", status=409)
            return JSONResponse(HealthContextResponse(ok=False, stored=False, error="health_context_off").model_dump(),
                                status_code=409)
        latest.reading = HealthReading(body.heart_rate, body.steps_today, body.workout_active, body.workout_type, ctx.now())
        log_event(ctx.logger, "health context", event="health_context", status=200)  # never the values
        return HealthContextResponse(ok=True, stored=True)
