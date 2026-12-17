"""Where the person is: which of their devices they're on, from each device's own report (docs/MAC_HANDS.md).

Each device reports its latest state (POST /hands/presence, bridge/hands/routes.py; the Mac's own is read here):
- phone: app "foreground" | "background", locked true/false
- watch: on_wrist true/false, raised true/false (wrist raised, screen on)
- mac:   idle_s (IOKit HIDIdleTime), locked (the login window's IOConsoleLocked)

`Whereabouts.on(now)` reads "phone" | "watch" | "mac" | "away": among the devices in use now (fresh and active),
the one that became active last; none in use is "away". `deliver_to(now)` is where her replies and reminders go: the
device in use, else a Watch on the wrist, else the phone. Kept in RAM only, the latest per device, never logged and
never with content; Delete All forgets it.
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from typing import Any, Mapping, Optional

from . import Result, Tool, ToolContext, schema

DEVICES = ("phone", "watch", "mac")
STALE = {"phone": timedelta(minutes=10), "watch": timedelta(minutes=10), "mac": timedelta(minutes=2)}
WATCH_RAISED_FOR = timedelta(seconds=60)
MAC_IDLE_S = 120
SAY = {"phone": "You're on your phone.", "watch": "You're on your Watch.", "mac": "You're on your laptop.",
       "away": "You don't seem to be on any of your devices right now."}


@dataclass
class Report:
    at: datetime
    active: bool
    worn: bool = False   # a Watch on the wrist: reachable even when not in use
    since: Optional[datetime] = None  # when it became active


def is_active(device: str, state: Mapping[str, Any]) -> bool:
    if device == "phone":
        return state.get("app") == "foreground" and not state.get("locked", False)
    if device == "watch":
        return bool(state.get("on_wrist")) and bool(state.get("raised"))
    if device == "mac":
        idle = state.get("idle_s")
        return not state.get("locked", False) and isinstance(idle, (int, float)) and idle < MAC_IDLE_S
    return False


@dataclass
class Whereabouts:
    latest: dict[str, Report] = field(default_factory=dict)

    def update(self, device: str, state: Mapping[str, Any], now: datetime) -> Report:
        if device not in DEVICES:
            raise ValueError(device)
        active = is_active(device, state)
        before = self.latest.get(device)
        since = before.since if (before and before.active and active and now - before.at <= STALE[device]) else None
        if active and since is None:
            since = now
            if device == "mac" and isinstance(state.get("idle_s"), (int, float)):
                since = now - timedelta(seconds=float(state["idle_s"]))
        report = Report(at=now, active=active, worn=device == "watch" and bool(state.get("on_wrist")), since=since)
        self.latest[device] = report
        return report

    def fresh(self, now: datetime) -> dict[str, Report]:
        return {d: r for d, r in self.latest.items() if now - r.at <= STALE[d]}

    def on(self, now: datetime) -> str:
        fresh = self.fresh(now)
        watch = fresh.get("watch")
        if watch and watch.active and watch.since and now - watch.since > WATCH_RAISED_FOR:
            fresh = {d: r for d, r in fresh.items() if d != "watch"} | {"watch": Report(watch.at, False, watch.worn)}
        active = [(r.since or r.at, d) for d, r in fresh.items() if r.active]
        if not active:
            return "away"
        return max(active)[1]

    def deliver_to(self, now: datetime) -> str:
        where = self.on(now)
        if where != "away":
            return where
        watch = self.fresh(now).get("watch")
        return "watch" if watch and watch.worn else "phone"

    def forget(self) -> None:
        self.latest.clear()


# ---- the Mac's own state ----

IDLE = re.compile(r'"HIDIdleTime"\s*=\s*(\d+)')
LOCKED = re.compile(r'"IOConsoleLocked"\s*=\s*(Yes|No)')


def mac_state(ctx: ToolContext) -> dict:
    """idle_s from IOHIDSystem's HIDIdleTime (nanoseconds) and locked from the Root's IOConsoleLocked."""
    state: dict[str, Any] = {}
    ran = ctx.run(["/usr/sbin/ioreg", "-c", "IOHIDSystem", "-d", "4"], timeout=5)
    m = IDLE.search(ran.out) if ran.ok else None
    if m:
        state["idle_s"] = int(m.group(1)) / 1e9
    ran = ctx.run(["/usr/sbin/ioreg", "-n", "Root", "-d", "1"], timeout=5)
    m = LOCKED.search(ran.out) if ran.ok else None
    state["locked"] = bool(m and m.group(1) == "Yes")
    return state


def keeper(ctx: ToolContext) -> Whereabouts:
    found = ctx.state.get("whereabouts")
    if found is None:
        found = ctx.state["whereabouts"] = Whereabouts()
        ctx.state.setdefault("on_forget", []).append(lambda c: c.state["whereabouts"].forget())
    return found


def where(args: Mapping, ctx: ToolContext) -> Result:
    keep = keeper(ctx)
    now = ctx.now()
    if ctx.state.get("read_mac_presence", True):
        keep.update("mac", mac_state(ctx), now)
    on = keep.on(now)
    return Result(SAY[on], {"on": on, "deliver_to": keep.deliver_to(now)})


TOOLS = (
    Tool("presence_where", "presence", "Which of your devices you're on now: phone, Watch, Mac, or away.", where,
         schema({}), title="Know which device you're on"),
)
