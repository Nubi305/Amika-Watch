"""Her knowledge of your day: next events, weather, home (D-36, D-37, D-38; docs/CONTEXT.md).

Routes (all authed):
- POST /calendar-context  the iPhone's next 1-3 events (bridge/calendar_context.py); 409 while Calendar is off
- POST /weather-location  the iPhone's location, rounded to ~1 km (bridge/weather.py); 409 while Weather is off
- GET  /weather           the cached forecast line (refreshed when older than 30 min)
- GET  /home              Home Assistant through OpenAmika: set up, connected, actions waiting (bridge/home.py)

Each part has its own switch in /settings (calendar_context_enabled, weather_enabled, home_context_enabled), all off by
default. Turning one off forgets what it held at once. Delete All clears all of it. Nothing here is written to
bridge.db or the log (values never; event names and status codes only).

Her context line (a `context_line_hooks` entry read by /talk, /audio and the streamed doors) gets the parts that are on, from what is
already held: no network call is made inside a turn. `ctx.state["day_context"].brief(now)` gives the morning brief
(bridge/moments.py, the heart piece) the same parts plus plain one-liners for the screen.
"""
from __future__ import annotations

import asyncio
from datetime import datetime, timedelta

from fastapi import FastAPI
from fastapi.responses import JSONResponse

from . import agent_gate
from .calendar_context import CalendarContextRequest, CalendarContextResponse, LatestCalendar
from .features import AppContext
from .home import CONTEXT_PART, HomeStatus, status_from
from .logging_setup import log_event
from .openamika_tools import filter_status, is_status_shaped
from .schemas import BridgeSettings, TalkContext
from .storage import StoreSpec
from .weather import OpenMeteo, WeatherLocationRequest, WeatherLocationResponse, WeatherResponse, WeatherService

HOME_RECHECK = timedelta(minutes=5)


class DayContext:
    def __init__(self, ctx: AppContext):
        self.ctx = ctx
        self.calendar = LatestCalendar()
        api = OpenMeteo(ctx.settings.open_meteo_url, ctx.settings.weather_unit, ctx.state.get("weather_transport"))
        self.weather = WeatherService(api, ctx.logger, ctx.now)
        self.home_connected = False  # last known; her context names the home only while it is connected
        self.home_checked: datetime | None = None
        self._home_task: asyncio.Task | None = None

    def _settings(self) -> BridgeSettings:
        return self.ctx.state.get("bridge_settings") or BridgeSettings()

    def on_settings(self, settings: BridgeSettings) -> None:
        """Called by bridge/user_settings.py on every change: a part turned off forgets what it held."""
        if not settings.calendar_context_enabled:
            self.calendar.forget()
        if not settings.weather_enabled:
            self.weather.forget()
        if not settings.home_context_enabled:
            self.home_connected, self.home_checked = False, None

    def wipe(self) -> int:
        removed = self.calendar.forget() + self.weather.forget()
        self.home_connected = False
        return removed

    def purge(self, now: datetime) -> int:
        return self.calendar.purge(now) + self.weather.purge(now)

    def count(self) -> int:
        return len(self.calendar.events) + int(self.weather.location is not None) + int(self.weather.forecast is not None)

    def parts(self, now: datetime) -> list[str]:
        settings = self._settings()
        parts: list[str] = []
        allowed = lambda tool: agent_gate.gate(self.ctx.state, tool) == "run"  # AGENT.md: only "on" reaches her context
        if settings.calendar_context_enabled and allowed("calendar.read"):
            parts += self.calendar.context_parts(now)
        if settings.weather_enabled and allowed("weather"):
            forecast = self.weather.usable(now)
            if forecast is not None:
                parts.append(f"weather where he is: {forecast.summary}")
        if settings.home_context_enabled and self.home_connected and allowed("home"):
            parts.append(CONTEXT_PART)
        return parts

    def context_hook(self, context: TalkContext) -> list[str]:
        """/talk: cached values only. A stale forecast starts a refresh for the next turn."""
        settings, now = self._settings(), self.ctx.now()
        if settings.weather_enabled:
            self.weather.refresh_in_background()
        if settings.home_context_enabled and (self.home_checked is None or now - self.home_checked > HOME_RECHECK):
            self._check_home_in_background()
        return self.parts(now)

    def _check_home_in_background(self) -> None:
        if self._home_task is not None and not self._home_task.done():
            return
        try:
            self._home_task = asyncio.get_running_loop().create_task(self.home_status())
        except RuntimeError:
            self._home_task = None

    def brief(self, now: datetime) -> dict:
        """For the morning brief: `parts` for her context (untrusted text labelled) and plain `lines` for his screen."""
        settings = self._settings()
        lines = []
        if settings.calendar_context_enabled and (first := self.calendar.summary(now)):
            lines.append(f"Next: {first}")
        forecast = self.weather.usable(now) if settings.weather_enabled else None
        if forecast is not None:
            lines.append(forecast.summary[:1].upper() + forecast.summary[1:])
        return {"parts": self.parts(now), "lines": lines}

    async def home_status(self) -> HomeStatus:
        settings = self._settings()
        tools = self.ctx.state.get("brain_tools")  # bridge/openamika_tools.py; absent: no approvals piece loaded
        mode = getattr(tools, "mode", "mock") if tools is not None else "mock"
        filtered: dict = {}
        openamika = mode
        if tools is not None:
            try:
                raw = await asyncio.wait_for(tools.status(), 5)
                filtered = filter_status(raw) if is_status_shaped(raw) else {}
                openamika = mode if is_status_shaped(raw) else "down"
            except Exception:
                openamika = "down"
        status = status_from(filtered, settings.home_context_enabled, bool(self.ctx.settings.home_assistant_url), openamika)
        self.home_connected = status.enabled and status.connected
        self.home_checked = self.ctx.now()
        return status


def register(app: FastAPI, ctx: AppContext) -> None:
    day = DayContext(ctx)
    ctx.state["day_context"] = day
    ctx.state.setdefault("context_line_hooks", []).append(day.context_hook)
    ctx.state.setdefault("settings_hooks", []).append(day.on_settings)
    # RAM only, registered like a table so the daily purge, Delete All and /debug's counts reach it.
    ctx.storage.register(StoreSpec("day_context", "", purge=lambda conn, now: day.purge(now),
                                   wipe=lambda conn: day.wipe(), count=lambda conn: day.count()))

    def refused(error: str, response_model):
        log_event(ctx.logger, "day context refused (off)", event=error.removesuffix("_off"), status=409)
        return JSONResponse(response_model(ok=False, error=error).model_dump(), status_code=409)

    @app.post("/calendar-context", response_model=CalendarContextResponse, dependencies=ctx.authed)
    async def calendar_context(body: CalendarContextRequest):
        if not day._settings().calendar_context_enabled:
            return refused("calendar_off", CalendarContextResponse)  # the iPhone should POST /settings again
        stored = day.calendar.store(body, ctx.now())
        log_event(ctx.logger, "calendar context", event="calendar", status=200, count=stored)  # never titles or times
        return CalendarContextResponse(ok=True, stored=stored)

    @app.post("/weather-location", response_model=WeatherLocationResponse, dependencies=ctx.authed)
    async def weather_location(body: WeatherLocationRequest):
        if not day._settings().weather_enabled:
            return refused("weather_off", WeatherLocationResponse)
        day.weather.set_location(body.latitude, body.longitude)
        await day.weather.refresh()
        log_event(ctx.logger, "weather location", event="weather_location", status=200)  # never the location
        return WeatherLocationResponse(ok=True, stored=True, weather=day.weather.response(True))

    @app.get("/weather", response_model=WeatherResponse, dependencies=ctx.authed)
    async def weather() -> WeatherResponse:
        enabled = day._settings().weather_enabled
        if enabled:
            await day.weather.refresh()
        return day.weather.response(enabled)

    @app.get("/home", response_model=HomeStatus, dependencies=ctx.authed)
    async def home() -> HomeStatus:
        return await day.home_status()
