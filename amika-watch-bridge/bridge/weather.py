"""Weather from Open-Meteo (D-37, docs/CONTEXT.md): free, no account, no key.

The iPhone sends its location only while the user has Weather on, rounded to two decimals (about 1 km); the Bridge
rounds again, so a precise fix never leaves this module. It is kept in RAM only, never logged, forgotten when Weather is
turned off and cleared by Delete All. The forecast is cached for 30 minutes. Her turns read the cache only: a slow or
failing Open-Meteo never holds or breaks a turn, it just leaves the weather out (a stale cache starts a refresh in the
background).

Data: Open-Meteo.com, CC BY 4.0 (attribution in the iPhone's Settings and docs/CONTEXT.md).
"""
from __future__ import annotations

import asyncio
import logging
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Any, Optional

import httpx
from pydantic import BaseModel, Field

from .logging_setup import log_event

CACHE_FOR = timedelta(minutes=30)
# A forecast older than this is not said at all (the cache is kept while refreshes fail, up to here).
USABLE_FOR = timedelta(hours=3)
TIMEOUT_S = 5.0
LOOKAHEAD_HOURS = 12
RAIN_CHANCE = 50  # percent: "light rain at 3pm" only when it is more likely than not
ATTRIBUTION = "Weather data by Open-Meteo.com (CC BY 4.0)"

# WMO weather interpretation codes, as Open-Meteo documents them.
WMO = {
    0: "clear", 1: "mainly clear", 2: "partly cloudy", 3: "overcast", 45: "fog", 48: "freezing fog",
    51: "light drizzle", 53: "drizzle", 55: "heavy drizzle", 56: "freezing drizzle", 57: "heavy freezing drizzle",
    61: "light rain", 63: "rain", 65: "heavy rain", 66: "freezing rain", 67: "heavy freezing rain",
    71: "light snow", 73: "snow", 75: "heavy snow", 77: "snow grains",
    80: "light showers", 81: "showers", 82: "heavy showers", 85: "light snow showers", 86: "heavy snow showers",
    95: "a thunderstorm", 96: "a thunderstorm with hail", 99: "a thunderstorm with heavy hail",
}


def wet(code: int) -> bool:
    """Drizzle, rain, snow, showers, thunderstorms (WMO 51 and up)."""
    return code >= 51 and code in WMO


class WeatherLocationRequest(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)


class WeatherLocationResponse(BaseModel):
    ok: bool
    stored: bool = False
    error: str = ""
    weather: Optional["WeatherResponse"] = None


class WeatherResponse(BaseModel):
    enabled: bool
    summary: str = ""  # "light rain at 3pm, 14C"; "" when there is nothing to say
    temperature: Optional[float] = None
    unit: str = "C"
    updated_at: Optional[str] = None
    error: str = ""  # weather_off | no_location | weather_unavailable
    attribution: str = ATTRIBUTION


WeatherLocationResponse.model_rebuild()


def rounded(latitude: float, longitude: float) -> tuple[float, float]:
    """Two decimals: about 1.1 km of latitude. Never more precise than this leaves the device or is kept."""
    return round(latitude, 2), round(longitude, 2)


@dataclass(frozen=True)
class Forecast:
    summary: str
    temperature: float | None
    fetched_at: datetime
    location: tuple[float, float]


def _num(value: Any) -> float | None:
    return float(value) if isinstance(value, (int, float)) and not isinstance(value, bool) else None


def _hour_text(stamp: str) -> str:
    """"2026-12-01T15:00" (Open-Meteo's local time with timezone=auto) -> "3pm"."""
    hour = int(stamp[11:13])
    return f"{hour % 12 or 12}{'am' if hour < 12 else 'pm'}"


def summarize(doc: Any, unit: str) -> tuple[str, float | None]:
    """Open-Meteo's forecast -> ("light rain at 3pm, 14C", current temperature). Raises ValueError on a bad shape."""
    if not isinstance(doc, dict) or not isinstance(doc.get("current"), dict) or not isinstance(doc.get("hourly"), dict):
        raise ValueError("not an Open-Meteo forecast")
    letter = "F" if unit == "fahrenheit" else "C"
    current, hourly = doc["current"], doc["hourly"]
    now_temp, now_code, now_time = _num(current.get("temperature_2m")), current.get("weather_code"), current.get("time")
    if now_temp is None or not isinstance(now_code, int) or not isinstance(now_time, str) or len(now_time) < 13:
        raise ValueError("current weather missing")
    times, temps, codes = hourly.get("time"), hourly.get("temperature_2m"), hourly.get("weather_code")
    chances = hourly.get("precipitation_probability") or []
    if not (isinstance(times, list) and isinstance(temps, list) and isinstance(codes, list)):
        raise ValueError("hourly forecast missing")
    if not isinstance(chances, list):
        chances = []
    start = next((i for i, t in enumerate(times) if isinstance(t, str) and t[:13] >= now_time[:13]), len(times))
    for i in range(start, min(len(times), len(temps), len(codes), start + LOOKAHEAD_HOURS)):
        code = codes[i]
        chance = _num(chances[i]) if i < len(chances) else None
        if isinstance(code, int) and wet(code) and (chance is None or chance >= RAIN_CHANCE):
            temp = _num(temps[i])
            when = "now" if i == start and wet(now_code) else f"at {_hour_text(str(times[i]))}"
            degrees = f", {round(temp)}{letter}" if temp is not None else ""
            return f"{WMO[code]} {when}{degrees}", now_temp
    sky = WMO.get(now_code, "")
    first = f"{sky}, " if sky else ""
    return f"{first}{round(now_temp)}{letter} now, dry for the next {LOOKAHEAD_HOURS} hours", now_temp


class OpenMeteo:
    """GET /v1/forecast through an injectable transport, so the tests need no network."""

    def __init__(self, base_url: str, unit: str, transport: httpx.AsyncBaseTransport | None = None):
        self.base_url, self.unit, self.transport = base_url.rstrip("/"), unit, transport

    async def forecast(self, latitude: float, longitude: float) -> dict:
        params = {"latitude": f"{latitude:.2f}", "longitude": f"{longitude:.2f}",
                  "current": "temperature_2m,weather_code",
                  "hourly": "temperature_2m,weather_code,precipitation_probability",
                  "forecast_days": "2", "timezone": "auto", "temperature_unit": self.unit}
        async with httpx.AsyncClient(timeout=TIMEOUT_S, transport=self.transport) as client:
            response = await client.get(f"{self.base_url}/v1/forecast", params=params)
        response.raise_for_status()
        return response.json()


class WeatherService:
    def __init__(self, api: OpenMeteo, logger: logging.Logger, now):
        self.api, self.logger, self.now = api, logger, now
        self.location: tuple[float, float] | None = None
        self.forecast: Forecast | None = None
        self.last_error = ""
        self._refreshing: asyncio.Task | None = None

    def set_location(self, latitude: float, longitude: float) -> None:
        location = rounded(latitude, longitude)
        if location != self.location:
            self.location = location
            if self.forecast is not None and self.forecast.location != location:
                self.forecast = None  # the forecast was for somewhere else

    def forget(self) -> int:
        had = int(self.location is not None) + int(self.forecast is not None)
        self.location, self.forecast, self.last_error = None, None, ""
        if self._refreshing is not None:
            self._refreshing.cancel()
            self._refreshing = None
        return had

    def purge(self, now: datetime) -> int:
        if self.forecast is not None and now - self.forecast.fetched_at > USABLE_FOR:
            self.forecast = None
            return 1
        return 0

    def fresh(self, now: datetime) -> bool:
        return self.forecast is not None and now - self.forecast.fetched_at < CACHE_FOR

    def usable(self, now: datetime) -> Forecast | None:
        if self.forecast is None or now - self.forecast.fetched_at > USABLE_FOR:
            return None
        return self.forecast

    async def refresh(self, force: bool = False) -> Forecast | None:
        """Fetches when the cache is older than 30 minutes (or `force`). Never raises. One Open-Meteo call at a time: a
        request that comes while a turn's background refresh runs waits for it and uses what it fetched."""
        running = self._refreshing
        if running is not None and not running.done() and running is not asyncio.current_task():
            await asyncio.shield(running)
        now = self.now()
        if self.location is None:
            return None
        if self.fresh(now) and not force:
            return self.forecast
        location = self.location
        try:
            doc = await asyncio.wait_for(self.api.forecast(*location), TIMEOUT_S + 1)
            summary, temperature = summarize(doc, self.api.unit)
        except asyncio.CancelledError:
            raise
        except Exception as exc:  # network, HTTP status, JSON, shape: all the same to her
            self.last_error = "weather_unavailable"
            kind = "bad_response" if isinstance(exc, ValueError) else type(exc).__name__
            log_event(self.logger, "weather unavailable", logging.WARNING, event="weather", error_kind=kind)
            return self.usable(now)
        if self.location != location:  # turned off or moved while the request ran
            return self.usable(now)
        self.forecast, self.last_error = Forecast(summary, temperature, self.now(), location), ""
        log_event(self.logger, "weather", event="weather", status=200)  # never the location or the forecast
        return self.forecast

    def refresh_in_background(self) -> None:
        """From a turn: start a refresh when the cache is stale, without waiting for it."""
        if self.location is None or self.fresh(self.now()):
            return
        if self._refreshing is not None and not self._refreshing.done():
            return
        try:
            self._refreshing = asyncio.get_running_loop().create_task(self.refresh())
        except RuntimeError:  # no running loop (a plain function call): nothing to start
            self._refreshing = None

    def response(self, enabled: bool) -> WeatherResponse:
        letter = "F" if self.api.unit == "fahrenheit" else "C"
        if not enabled:
            return WeatherResponse(enabled=False, unit=letter, error="weather_off")
        if self.location is None:
            return WeatherResponse(enabled=True, unit=letter, error="no_location")
        forecast = self.usable(self.now())
        if forecast is None:
            return WeatherResponse(enabled=True, unit=letter, error=self.last_error or "weather_unavailable")
        return WeatherResponse(enabled=True, summary=forecast.summary, temperature=forecast.temperature, unit=letter,
                               updated_at=forecast.fetched_at.isoformat(timespec="seconds"), error=self.last_error)
