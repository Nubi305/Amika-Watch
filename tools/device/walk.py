"""The device check: Amika on the real iPhone, walked and looked at from the Mac (docs/PHONE_EYES.md).

Steps, each from a fresh launch of the app so one step's screen never leans on the last:
  launch      the app comes to the front                                   (screen checks)
  home        the Amika tab: her face, the typed line's field              (screen checks with her face)
  settings    the Settings tab and its groups                              (screen checks)
  watch       Settings > Setup: the Apple Watch line says "Connected."      (screen checks)
  typed_turn  Home: type a made-up line, send it, and wait for her answer  (screen checks with her face)
  lite        Settings > Her Mind: Lite Amika's line says it is ready      (screen checks)
  device_day  (with --device-day) Lab > Device day: "Measured on: this iPhone", the 10 scripted turns, the report

Every step takes one screenshot, kept on the Mac under the store's root (never in the repository), and the store
keeps at most KEEP_RUNS runs and none older than KEEP_DAYS. Waits poll for what they wait for and give up at their
bound (POLL_S, at most 600 s; R-97200). Nothing here reads or keeps a phone identifier.
"""
from __future__ import annotations

import re
import shutil
import time
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Callable, Optional, Sequence

from .checks import FAIL, NOT_MEASURED, PASS, Check, screen_checks
from .driver import DriverError, PhoneDriver, Screen

REPO = Path(__file__).resolve().parents[2]
KEEP_RUNS = 5
KEEP_DAYS = 7
POLL_S = 2.0
TURN_WAIT_S = 120.0
DEVICE_DAY_WAIT_S = 600.0
TYPED_LINE = "What time is it?"  # made up, harmless, the same each run
LITE_READY = "Lite Amika is ready on this iPhone."
WATCH_OK = "Connected."
TAB = {name: (f'role=tab label="{name}"', f'role=button label="{name}"') for name in ("Amika", "Settings")}

# What a person still does by hand (no tool reaches the Watch; the pocket day needs a day).
MANUAL = (
    "Watch: all of docs/WATCH_CHECK_16.md (steps 1-12: Talk, mic level, wrist down, closing apps, Airplane Mode, "
    "Siri, the quiet minute, the hour, the stop phrases). iph drives the iPhone only.",
    "Device day steps 3-6 (docs/DEVICE_DAY.md): the pocket day with the Watch, and the evening's report.",
    "Look at the screenshots: text cut short with \"...\", colours and contrast are not checked by the tool.",
)


@dataclass
class Step:
    name: str
    verdict: str = NOT_MEASURED
    lines: list[str] = field(default_factory=list)
    checks: list[Check] = field(default_factory=list)
    shot: Optional[str] = None  # the screenshot's file name, in the run's folder on the Mac

    def fail(self, line: str) -> "Step":
        self.verdict, self.lines = FAIL, self.lines + [line]
        return self


@dataclass
class Run:
    started: datetime
    folder: Path
    steps: list[Step] = field(default_factory=list)
    device_day_report: Optional[str] = None

    @property
    def verdict(self) -> str:
        verdicts = [s.verdict for s in self.steps]
        if FAIL in verdicts:
            return FAIL
        if verdicts and all(v == PASS for v in verdicts):
            return PASS
        return NOT_MEASURED


class ShotStore:
    """Screenshots on the Mac: one folder per run under `root`, pruned to KEEP_RUNS and KEEP_DAYS."""

    def __init__(self, root: Path, keep_runs: int = KEEP_RUNS, keep_days: int = KEEP_DAYS,
                 now: Callable[[], datetime] = lambda: datetime.now(timezone.utc)):
        root = Path(root).expanduser().resolve()
        if root == REPO or REPO in root.parents:
            raise ValueError("screenshots stay out of the repository: choose a folder outside it")
        self.root, self.keep_runs, self.keep_days, self.now = root, keep_runs, keep_days, now

    def new_run(self) -> Path:
        self.prune()
        stamp = self.now().strftime("%Y%m%dT%H%M%SZ")
        folder = self.root / f"run-{stamp}"
        n = 2
        while folder.exists():
            folder = self.root / f"run-{stamp}-{n}"
            n += 1
        folder.mkdir(parents=True, mode=0o700)
        return folder

    def runs(self) -> list[Path]:
        if not self.root.is_dir():
            return []
        return sorted(p for p in self.root.iterdir() if p.is_dir() and p.name.startswith("run-"))

    def prune(self, keep: Optional[int] = None) -> list[Path]:
        keep = self.keep_runs if keep is None else keep
        cutoff = self.now() - timedelta(days=self.keep_days)
        gone = []
        runs = self.runs()
        for i, folder in enumerate(runs):
            stamp = _stamp_of(folder.name)
            too_many = i < len(runs) - keep
            if too_many or (stamp is not None and stamp < cutoff):
                shutil.rmtree(folder, ignore_errors=True)
                gone.append(folder)
        return gone


def _stamp_of(name: str) -> Optional[datetime]:
    m = re.match(r"run-(\d{8}T\d{6}Z)", name)
    if not m:
        return None
    return datetime.strptime(m.group(1), "%Y%m%dT%H%M%SZ").replace(tzinfo=timezone.utc)


class Walk:
    def __init__(self, driver: PhoneDriver, store: ShotStore, app: str = "Amika",
                 sleep: Callable[[float], None] = time.sleep, clock: Callable[[], float] = time.monotonic):
        self.phone, self.store, self.app, self.sleep, self.clock = driver, store, app, sleep, clock

    # ---- helpers ----

    def _tap_any(self, selectors: Sequence[str]) -> None:
        last: Optional[DriverError] = None
        for selector in selectors:
            try:
                self.phone.tap(selector)
                return
            except DriverError as e:
                if e.code not in ("not_found", "ambiguous_selector"):
                    raise
                last = e
        raise last or DriverError("nothing to tap", "not_found")

    def _launch(self) -> None:
        self.phone.launch(self.app, restart=True)

    def _wait_for(self, until: Callable[[Screen], bool], bound_s: float) -> Optional[Screen]:
        """Reads the screen every POLL_S until `until` holds or `bound_s` passes (at most 600 s)."""
        bound_s = min(bound_s, 600.0)
        start = self.clock()
        while True:
            try:
                screen = self.phone.read()
                if until(screen):
                    return screen
            except DriverError as e:
                if e.code != "pending":
                    raise
            if self.clock() - start >= bound_s:
                return None
            self.sleep(POLL_S)

    def _look(self, step: Step, run: Run, face: bool) -> Screen:
        """Screenshot, read, and the screen checks; the step's verdict from them unless it failed already."""
        name = f"{len(run.steps) + 1:02d}-{step.name}.png"
        path = run.folder / name
        shot: Optional[Path] = None
        try:
            self.phone.screenshot(path)
            if path.is_file() and path.stat().st_size > 0:
                shot, step.shot = path, name
        except DriverError as e:
            step.lines.append(f"No screenshot ({e.code or e}).")
        screen = self.phone.read()
        step.checks = screen_checks(screen, shot, face=face)
        if step.verdict != FAIL:
            verdicts = [c.verdict for c in step.checks]
            step.verdict = FAIL if FAIL in verdicts else (PASS if all(v == PASS for v in verdicts) else NOT_MEASURED)
        return screen

    def _step(self, run: Run, name: str, body: Callable[[Step], None]) -> Step:
        step = Step(name)
        try:
            body(step)
        except DriverError as e:
            step.fail(f"The phone didn't do it: {e}.")
        run.steps.append(step)
        return step

    # ---- the steps ----

    def launch(self, step: Step, run: Run) -> None:
        self._launch()
        self._look(step, run, face=False)

    def home(self, step: Step, run: Run) -> None:
        self._launch()
        self._tap_any(TAB["Amika"])
        screen = self._look(step, run, face=True)
        if screen.first("homeInput") is None:
            step.fail("The typed line's field (homeInput) isn't on Home.")

    def settings(self, step: Step, run: Run) -> None:
        self._launch()
        self._tap_any(TAB["Settings"])
        screen = self._look(step, run, face=False)
        if screen.first("settingsGroup.about") is None and screen.first("settingsSetup") is None:
            step.fail("Settings' groups aren't on screen.")

    def watch(self, step: Step, run: Run) -> None:
        self._launch()
        self._tap_any(TAB["Settings"])
        self.phone.tap("id=settingsSetup")
        screen = self._look(step, run, face=False)
        line = screen.text("setupLine-watch")
        if line is None:
            step.fail("Setup has no Apple Watch line.")
        elif line.strip() != WATCH_OK:
            step.fail(f"Apple Watch: {line.strip()}")
        else:
            step.lines.append("Apple Watch: Connected. (The Watch's own checks stay manual.)")

    def typed_turn(self, step: Step, run: Run) -> None:
        self._launch()
        self._tap_any(TAB["Amika"])
        before = [e.label or e.value for e in self.phone.read().by_id("homeHerLine")]
        self.phone.tap("id=homeInput")
        self.phone.type(TYPED_LINE)
        self.phone.tap("id=homeSend")
        started = self.clock()

        def answered(screen: Screen) -> bool:
            now = [e.label or e.value for e in screen.by_id("homeHerLine")]
            return bool(now) and now != before and bool((now[-1] or "").strip())
        got = self._wait_for(answered, TURN_WAIT_S)
        took = self.clock() - started
        if got is None:
            step.fail(f"No answer from her within {TURN_WAIT_S:.0f} s.")
        else:
            step.lines.append(f"She answered in about {took:.0f} s (from the tap on Send to her line on screen).")
        self._look(step, run, face=True)

    def lite(self, step: Step, run: Run) -> None:
        self._launch()
        self._tap_any(TAB["Settings"])
        self.phone.tap("id=settingsGroup.mind")
        self.phone.scroll_to("liteBargeIn")  # Lite Amika's section, below Art and Brain
        screen = self._look(step, run, face=False)
        lines = [e.label or "" for e in screen.elements if (e.label or "").startswith("Lite Amika")]
        if LITE_READY in lines:
            step.lines.append(LITE_READY)
        elif lines:
            step.fail(lines[0])
        else:
            if step.verdict != FAIL:
                step.verdict = NOT_MEASURED
            step.lines.append("Lite Amika's line isn't on Her Mind's screen: not measured.")

    def device_day(self, step: Step, run: Run) -> None:
        self._launch()
        self._tap_any(TAB["Settings"])
        self.phone.tap("id=settingsGroup.about")
        self.phone.scroll_to("labLink")
        self.phone.tap("id=labLink")
        self.phone.scroll_to("deviceDayLink")
        self.phone.tap("id=deviceDayLink")
        where = self.phone.read().text("deviceWhere") or ""
        if "this iPhone" not in where:
            step.fail(f"Device day says: {where or 'nothing'} (wanted: Measured on: this iPhone).")
            self._look(step, run, face=False)
            return
        self.phone.tap("id=deviceRunStart")
        got = self._wait_for(lambda s: "Last run: 10 turns" in (s.text("deviceRunProgress") or ""), DEVICE_DAY_WAIT_S)
        if got is None:
            step.fail(f"The 10 scripted turns didn't finish within {DEVICE_DAY_WAIT_S:.0f} s.")
        else:
            run.device_day_report = got.text("deviceReport")
            step.lines.append("10 scripted turns ran; the report's numbers are in device-day.txt beside the screenshots.")
            if run.device_day_report:
                (run.folder / "device-day.txt").write_text(run.device_day_report + "\n", encoding="utf-8")
        self._look(step, run, face=False)

    def run(self, device_day: bool = False) -> Run:
        run = Run(started=self.store.now(), folder=self.store.new_run())
        names = ["launch", "home", "settings", "watch", "typed_turn", "lite"] + (["device_day"] if device_day else [])
        for name in names:
            body = getattr(self, name)
            self._step(run, name, lambda step, body=body: body(step, run))
        self.store.prune()
        return run
