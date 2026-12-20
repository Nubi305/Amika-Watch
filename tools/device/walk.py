"""The device walk: Amika on the real iPhone, walked and looked at from the Mac (docs/PHONE_EYES.md).

One run, in order (each step's screen is screenshotted and checked: her face where she is, no error banner, the
text fits):
  preflight   iph doctor --no-touch-test (check names only), the phone unlocked, no call in front, the Auto-Lock note
  launch      the app by its bundle id; it comes to the front
  setup       only if first-run setup shows: through each step, Later for her mind, just the iPhone and Watch
  build       Settings > About & Debug > Debug Info: the "iPhone and Watch app" row's version and build
  home        the Amika tab: her face and the message field
  chat        the Chat tab: its message field
  settings    the Settings tab and its groups
  appearance  Settings > Appearance
  working     the "Is she working?" page, when the build has one (looked for by its words; absent is no failure)
  lite        Settings > Her Mind: Lite Amika's line
  turn-*      three typed turns in Chat (TURNS): her reply, the time to her first words and to her whole reply, and
              for the reminder whether she booked it ("I'll remind you": she says it only once iOS has it pending)
  device_day  (with --device-day) Lab > Device day's 10 scripted turns

Permission prompts: only notifications, microphone and speech recognition are allowed (what Amika needs); any other is
declined and named in the report by its kind. A locked phone or a call in progress stops the walk with a plain line.
Screenshots stay on the Mac under the store's root (never in the repository); the store keeps KEEP_RUNS runs and
none older than KEEP_DAYS. Waits poll for what they wait for and give up at their bound (at most 600 s; R-97200).
Nothing here reads or keeps a phone identifier.
"""
from __future__ import annotations

import re
import shutil
import time
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Callable, Optional, Sequence

from .checks import ABSENT, FAIL, NOT_MEASURED, PASS, Check, screen_checks
from .driver import DriverError, PhoneDriver, Screen

HERE = Path(__file__).resolve().parent
KEEP_RUNS = 5
KEEP_DAYS = 7
POLL_S = 2.0
TURN_POLL_S = 0.5          # her reply's clock reads this often (each read itself takes a moment)
TURN_WAIT_S = 120.0
SETUP_MAX_STEPS = 14
DEVICE_DAY_WAIT_S = 600.0
STORE = Path("~/Amika-Private/device-walk")
# The typed turns, the lead's three, the same every run.
TURNS = (("hi", "hi"), ("reminder", "remind me to drink water in 10 minutes"), ("abilities", "what can you do?"))
BOOKED = "I'll remind you"       # her line once iOS lists the notification as pending (HandsReminder.swift)
NOT_BOOKED = ("notifications are off", "I couldn't set that")
HER = "Amika: "                  # Chat's rows: "Amika: <text>" (finished) and streamingDraft (still coming)
YOU = "You: "                    # the person's rows: "You: <text>" (AmikaComponents.swift)
LITE_READY = "Lite Amika is ready on this iPhone."
BUILD_ROW = "iPhone and Watch app"
BUILD = re.compile(r"(\d+(?:\.\d+)*)\s*\((\d+)\)")
WORKING = "Is she working"
TABS = ("Amika", "Chat", "Settings")
TAB = {name: (f'role=tab label="{name}"', f'role=button label="{name}"', f'label="{name}"') for name in TABS}
# First-run setup's buttons, by the step's own choice (AmikaPhone/Onboarding/OnboardingViews.swift); the first one on
# screen is tapped. Never: onboardingMindDownload (a download), onboardingAddMac (the Mac path), onboardingDemo.
SETUP_FORWARD = ("onboardingMindLater", "onboardingJustPhone", "onboardingAgree", "onboardingAllow", "onboardingFinish",
                 "onboardingNext", "onboardingSkip")
SETUP_NEVER = ("onboardingMindDownload", "onboardingAddMac", "onboardingDemo")
# Permission prompts: what Amika needs is allowed; anything else is declined. Matched on the prompt's own words.
NEEDED = (("notifications", re.compile(r"send you notifications", re.I)),
          ("microphone", re.compile(r"\bmicrophone\b", re.I)),
          ("speech recognition", re.compile(r"speech recognition", re.I)))
OTHER_KINDS = (("location", re.compile(r"location", re.I)), ("contacts", re.compile(r"contacts", re.I)),
               ("calendars", re.compile(r"calendar", re.I)), ("photos", re.compile(r"photo", re.I)),
               ("camera", re.compile(r"camera", re.I)), ("health", re.compile(r"health", re.I)),
               ("tracking", re.compile(r"track", re.I)), ("local network", re.compile(r"local network", re.I)),
               ("music", re.compile(r"music|media", re.I)), ("reminders", re.compile(r"reminders", re.I)))
ALLOW = ("Allow", "Allow While Using App", "OK")
DECLINE = ("Don't Allow", "Don’t Allow", "Ask App Not to Track", "Not Now", "Cancel")
PROMPT = re.compile(r"would like to|wants to|access to|to use your|send you notifications|to track your", re.I)
CALL_APPS = ("com.apple.InCallService",)  # the call screen in front (not measured on iOS 27: the error words also stop it)

# What a person still does by hand.
MANUAL = (
    "Watch: all of docs/WATCH_CHECK_16.md (steps 1-12). iph drives the iPhone only.",
    "Device day steps 3-6 (docs/DEVICE_DAY.md): the pocket day with the Watch, and the evening's report.",
    "Look at the screenshots: text cut short with \"...\", colours and contrast are not checked by the tool.",
    "The reminder turn books a real reminder for 10 minutes later: it rings on the phone (that is the check).",
)


class Stop(Exception):
    """The walk can't go on (a locked phone, a call, doctor not ready): the rest of the steps don't run."""


@dataclass
class Turn:
    name: str
    said: str
    reply: Optional[str] = None
    first_s: Optional[float] = None    # Send to her first words on screen
    whole_s: Optional[float] = None    # Send to her finished reply
    booked: Optional[bool] = None      # the reminder turn only


@dataclass
class Step:
    name: str
    verdict: str = NOT_MEASURED
    lines: list[str] = field(default_factory=list)
    checks: list[Check] = field(default_factory=list)
    shots: list[str] = field(default_factory=list)  # file names in the run's folder on the Mac

    def fail(self, line: str) -> "Step":
        self.verdict, self.lines = FAIL, self.lines + [line]
        return self

    @property
    def shot(self) -> Optional[str]:
        return self.shots[0] if self.shots else None


@dataclass
class Run:
    started: datetime
    folder: Path
    app: str = ""
    steps: list[Step] = field(default_factory=list)
    turns: list[Turn] = field(default_factory=list)
    prompts: list[tuple[str, str]] = field(default_factory=list)  # (kind, "allowed" | "declined")
    build: Optional[str] = None
    stopped: Optional[str] = None
    notes: list[str] = field(default_factory=list)
    device_day_report: Optional[str] = None

    @property
    def verdict(self) -> str:
        verdicts = [s.verdict for s in self.steps if s.verdict != ABSENT]
        if self.stopped or FAIL in verdicts:
            return FAIL
        if verdicts and all(v == PASS for v in verdicts):
            return PASS
        return NOT_MEASURED


def _repo_of(path: Path) -> Optional[Path]:
    """The repository this folder sits in, if any (a copy under ~/Amika-Private has none)."""
    for parent in (path, *path.parents):
        if (parent / ".git").exists() and (parent / "project.yml").is_file():
            return parent
    return None


class ShotStore:
    """Screenshots on the Mac: one folder per run, named by its local date (`2026-12-20`, then `2026-12-20-2`), under
    `root`, pruned to KEEP_RUNS and KEEP_DAYS. Only folders named that way are ever removed."""

    NAME = re.compile(r"^(\d{4}-\d{2}-\d{2})(?:-(\d+))?$")

    def __init__(self, root: Path, keep_runs: int = KEEP_RUNS, keep_days: int = KEEP_DAYS,
                 now: Callable[[], datetime] = lambda: datetime.now(timezone.utc)):
        root = Path(root).expanduser().resolve()
        repo = _repo_of(HERE)
        if repo is not None and (root == repo or repo in root.parents):
            raise ValueError("screenshots stay out of the repository: choose a folder outside it")
        self.root, self.keep_runs, self.keep_days, self.now = root, keep_runs, keep_days, now

    def new_run(self) -> Path:
        self.prune()
        day = self.now().astimezone().strftime("%Y-%m-%d")
        folder, n = self.root / day, 2
        while folder.exists():
            folder, n = self.root / f"{day}-{n}", n + 1
        self.root.mkdir(parents=True, exist_ok=True, mode=0o700)
        folder.mkdir(mode=0o700)
        return folder

    def runs(self) -> list[Path]:
        if not self.root.is_dir():
            return []
        found = [p for p in self.root.iterdir() if p.is_dir() and self.NAME.match(p.name)]
        return sorted(found, key=self._order)

    def _order(self, p: Path) -> tuple[str, int]:
        m = self.NAME.match(p.name)
        assert m is not None
        return m.group(1), int(m.group(2) or 1)

    def prune(self, keep: Optional[int] = None) -> list[Path]:
        keep = self.keep_runs if keep is None else keep
        cutoff = (self.now() - timedelta(days=self.keep_days)).astimezone().strftime("%Y-%m-%d")
        gone = []
        runs = self.runs()
        for i, folder in enumerate(runs):
            too_many = i < len(runs) - keep
            if too_many or self._order(folder)[0] < cutoff:
                shutil.rmtree(folder, ignore_errors=True)
                gone.append(folder)
        return gone


class Walk:
    def __init__(self, driver: PhoneDriver, store: ShotStore, app: str,
                 sleep: Callable[[float], None] = time.sleep, clock: Callable[[], float] = time.monotonic):
        self.phone, self.store, self.app, self.sleep, self.clock = driver, store, app, sleep, clock
        self._run: Optional[Run] = None

    # ---- helpers ----

    def _tap_any(self, selectors: Sequence[str]) -> None:
        last: Optional[DriverError] = None
        for selector in selectors:
            try:
                self.phone.tap(selector)
                return
            except DriverError as e:
                if e.code not in ("not_found", "ambiguous_selector", "no_match"):
                    raise
                last = e
        raise last or DriverError("nothing to tap", "not_found")

    def _tab(self, name: str) -> None:
        self._tap_any(TAB[name])
        self._prompts()

    def _read(self) -> Screen:
        return self.phone.read()

    def _wait_for(self, until: Callable[[Screen], bool], bound_s: float, poll_s: float = POLL_S) -> Optional[Screen]:
        """Reads the screen every `poll_s` until `until` holds or `bound_s` passes (at most 600 s). Permission
        prompts met on the way are answered (`_prompts`)."""
        bound_s = min(bound_s, 600.0)
        start = self.clock()
        while True:
            try:
                screen = self._read()
                if self._prompt_on(screen):
                    screen = self._read()
                if until(screen):
                    return screen
            except DriverError as e:
                if e.code != "pending":
                    raise
            if self.clock() - start >= bound_s:
                return None
            self.sleep(poll_s)

    def _prompts(self) -> None:
        """Answers any permission prompt on screen now (up to three in a row)."""
        for _ in range(3):
            if not self._prompt_on(self._read()):
                return

    def _prompt_on(self, screen: Screen) -> bool:
        """A permission prompt on `screen`: allowed if Amika needs it, else declined. True if one was answered."""
        buttons = {(e.label or "").strip() for e in screen.elements if e.role in ("button", "alert_button")}
        allow = [b for b in ALLOW if b in buttons]
        decline = [b for b in DECLINE if b in buttons]
        if not (allow and decline):
            return False
        words = " ".join(e.label or "" for e in screen.elements if e.role not in ("button", "alert_button"))
        if not PROMPT.search(words):
            return False
        run = self._run
        for kind, pattern in NEEDED:
            if pattern.search(words):
                self.phone.tap(f'role=button label="{allow[0]}"')
                if run is not None:
                    run.prompts.append((kind, "allowed"))
                return True
        kind = next((k for k, pattern in OTHER_KINDS if pattern.search(words)), "another permission")
        self.phone.tap(f'role=button label="{decline[0]}"')
        if run is not None:
            run.prompts.append((kind, "declined"))
        return True

    def _shot(self, step: Step, run: Run, tag: str = "") -> Optional[Path]:
        name = f"{len(run.steps):02d}-{step.name}{('-' + tag) if tag else ''}.png"
        path = run.folder / name
        try:
            self.phone.screenshot(path)
        except DriverError as e:
            if e.code in ("phone_locked", "call_in_progress"):
                raise
            step.lines.append(f"No screenshot ({e.code or 'failed'}).")
            return None
        if path.is_file() and path.stat().st_size > 0:
            step.shots.append(name)
            return path
        return None

    def _look(self, step: Step, run: Run, face: bool, tag: str = "") -> Screen:
        """Screenshot, read, and the screen checks; the step's verdict from them unless it failed already."""
        shot = self._shot(step, run, tag)
        screen = self._read()
        step.checks = screen_checks(screen, shot, face=face)
        if step.verdict not in (FAIL, ABSENT):
            verdicts = [c.verdict for c in step.checks]
            step.verdict = FAIL if FAIL in verdicts else (PASS if all(v == PASS for v in verdicts) else NOT_MEASURED)
        return screen

    def _step(self, run: Run, name: str, body: Callable[[Step], None]) -> Step:
        step = Step(name)
        run.steps.append(step)
        try:
            body(step)
        except DriverError as e:
            if e.code == "phone_locked":
                step.fail("The phone locked.")
                raise Stop("The phone locked during the walk: unlock it, keep it awake, and run the walk again.")
            if e.code == "not_installed":
                step.fail("iph isn't there.")
                raise Stop("iph isn't at the path given: tools/device/install_iphone_cli.sh puts it at "
                           "~/Amika-Private/iphone-cli/bin/iph.")
            if e.code == "setup_showing":
                step.fail("First-run setup is still on screen, so this step can't reach the app.")
                return step
            if e.code == "call_in_progress":
                step.fail("A call is in progress.")
                raise Stop("A phone or FaceTime call is in progress: the phone refuses input. End it and run again.")
            step.fail(f"The phone didn't do it ({e.code or 'failed'}).")
        return step

    def _launch(self) -> None:
        self.phone.launch(self.app, restart=True)

    def _settings_root(self) -> None:
        self._launch()
        self._finish_setup_quietly()
        self._tab("Settings")

    def _finish_setup_quietly(self) -> None:
        """Every step starts from a fresh launch; if setup still shows (it ran out of steps), say so once."""
        screen = self._read()
        if screen.first("onboardingTitle") is not None:
            raise DriverError("setup is still on screen", "setup_showing")

    # ---- the steps ----

    def preflight(self, step: Step, run: Run) -> None:
        doctor = self.phone.doctor()
        if not doctor.ok:
            step.fail("iph doctor: not ready: " + ", ".join(doctor.failing) + ".")
            raise Stop("The phone isn't ready for iph (doctor's failing checks are named above). Run "
                       "`~/Amika-Private/iphone-cli/bin/iph doctor --no-touch-test` and do what it asks; "
                       "don't paste its output anywhere.")
        step.lines.append("iph doctor: every required check passed (touch_input is skipped by --no-touch-test).")
        screen = self._read()
        if screen.app in CALL_APPS:
            step.fail("A call is on screen.")
            raise Stop("A call is in progress: the phone refuses input. End it and run again.")
        step.lines.append("The phone is unlocked and no call screen is in front.")
        step.verdict = PASS
        run.notes.append("Auto-Lock: keep the phone awake for the walk (about 5-10 minutes). If it locks, the walk "
                         "stops; Settings > Display & Brightness > Auto-Lock > Never for the run, then put it back.")

    def launch(self, step: Step, run: Run) -> None:
        self._launch()
        self._prompts()
        screen = self._look(step, run, face=False)
        if screen.app and screen.app != self.app:
            step.fail("Another app is in front after the launch.")

    def setup(self, step: Step, run: Run) -> None:
        self._launch()
        screen = self._read()
        if screen.first("onboardingTitle") is None:
            step.verdict = ABSENT
            step.lines.append("Setup is already done on this phone.")
            return
        seen = []
        for n in range(SETUP_MAX_STEPS):
            screen = self._read()
            title = screen.text("onboardingTitle")
            if title is None:
                break
            self._shot(step, run, f"{n + 1:02d}")
            seen.append(title.strip())
            tap = next((i for i in SETUP_FORWARD if screen.first(i) is not None), None)
            if tap is None:
                step.fail(f"Setup's \"{title.strip()}\" has no way forward the walk may take.")
                return
            self.phone.tap(f"id={tap}")
            self._prompts()
        else:
            step.fail(f"Setup didn't finish within {SETUP_MAX_STEPS} steps.")
            return
        step.lines.append("Setup, step by step: " + " > ".join(seen) + ".")
        screen = self._look(step, run, face=False, tag="done")
        if screen.first("demoModeBanner") is not None:
            step.fail("Setup ended in Demo Mode: she isn't live.")

    def home(self, step: Step, run: Run) -> None:
        self._launch()
        self._finish_setup_quietly()
        self._tab("Amika")
        screen = self._look(step, run, face=True)
        if screen.first("homeInput") is None:
            step.fail("The message field (homeInput) isn't on Home.")

    def chat(self, step: Step, run: Run) -> None:
        self._launch()
        self._finish_setup_quietly()
        self._tab("Chat")
        screen = self._look(step, run, face=False)
        if screen.first("chatInput") is None:
            step.fail("Chat's message field (chatInput) isn't there.")

    def settings(self, step: Step, run: Run) -> None:
        self._settings_root()
        screen = self._look(step, run, face=False)
        if screen.first("settingsGroup.about") is None and screen.first("settingsSetup") is None:
            step.fail("Settings' groups aren't on screen.")

    def appearance(self, step: Step, run: Run) -> None:
        self._settings_root()
        self.phone.scroll_to("id=settingsGroup.appearance")
        self.phone.tap("id=settingsGroup.appearance")
        screen = self._look(step, run, face=False)
        if screen.first("themePicker") is None:
            step.fail("Appearance's theme choice (themePicker) isn't there.")

    def working(self, step: Step, run: Run) -> None:
        self._settings_root()
        for group in (None, "settingsGroup.about"):
            if group is not None:
                self.phone.scroll_to(f"id={group}")
                self.phone.tap(f"id={group}")
            try:
                self.phone.scroll_to(f'label~="{WORKING}"')
                self.phone.tap(f'label~="{WORKING}"')
            except DriverError as e:
                if e.code in ("phone_locked", "call_in_progress"):
                    raise
                continue
            self._look(step, run, face=False)
            step.lines.append("The \"Is she working?\" page opened.")
            return
        step.verdict = ABSENT
        step.lines.append("No \"Is she working?\" page in Settings or About & Debug on this build.")

    def build(self, step: Step, run: Run) -> None:
        self._settings_root()
        self.phone.scroll_to("id=settingsGroup.about")
        self.phone.tap("id=settingsGroup.about")
        self.phone.scroll_to("id=debugInfoLink")
        self.phone.tap("id=debugInfoLink")
        self.phone.scroll_to(f'label~="{BUILD_ROW}"')
        screen = self._look(step, run, face=False)
        for e in screen.elements:
            text = " ".join(t for t in (e.label, e.value) if t)
            if text.startswith(BUILD_ROW):
                m = BUILD.search(text)
                if m:
                    run.build = f"{m.group(1)} ({m.group(2)})"
                    step.lines.append(f"Version {run.build} (Debug Info, \"{BUILD_ROW}\").")
                    return
        step.fail(f"Debug Info has no \"{BUILD_ROW}\" row with a version and build.")

    def lite(self, step: Step, run: Run) -> None:
        self._settings_root()
        self.phone.scroll_to("id=settingsGroup.mind")
        self.phone.tap("id=settingsGroup.mind")
        self.phone.scroll_to("id=liteBargeIn")  # Lite Amika's section, below Art and Brain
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

    def turn(self, step: Step, run: Run, name: str, said: str) -> None:
        turn = Turn(name, said)
        run.turns.append(turn)
        self._launch()
        self._finish_setup_quietly()
        self._tab("Chat")
        earlier = _mine(self._read(), said)  # an earlier run's same line, and her reply to it, are not this turn's
        self.phone.tap("id=chatInput")
        self.phone.type(said)
        self.phone.tap("id=chatSend")
        sent = self.clock()

        def sent_now(screen: Screen) -> bool:
            return _mine(screen, said) > earlier

        def first_words(screen: Screen) -> bool:
            return sent_now(screen) and (bool(_draft(screen)) or bool(_replies_to(screen, said)))

        def whole(screen: Screen) -> bool:
            return sent_now(screen) and bool(_replies_to(screen, said)) and not _draft(screen)
        if self._wait_for(first_words, TURN_WAIT_S, TURN_POLL_S) is not None:
            turn.first_s = self.clock() - sent
        got = self._wait_for(whole, TURN_WAIT_S, TURN_POLL_S)
        if got is None:
            step.fail(f"No finished reply from her within {TURN_WAIT_S:.0f} s.")
            self._look(step, run, face=False)
            return
        turn.whole_s = self.clock() - sent
        turn.reply = " ".join(_replies_to(got, said))
        if name == "reminder":
            turn.booked = BOOKED.lower() in turn.reply.lower() and not any(
                w.lower() in turn.reply.lower() for w in NOT_BOOKED)
            if not turn.booked:
                step.fail("She didn't book the reminder (no \"I'll remind you\").")
        self._look(step, run, face=False)
        if got.first("demoModeBanner") is not None:
            step.fail("Demo Mode is on: that reply isn't her live mind.")

    def device_day(self, step: Step, run: Run) -> None:
        self._settings_root()
        self.phone.scroll_to("id=settingsGroup.about")
        self.phone.tap("id=settingsGroup.about")
        self.phone.scroll_to("id=labLink")
        self.phone.tap("id=labLink")
        self.phone.scroll_to("id=deviceDayLink")
        self.phone.tap("id=deviceDayLink")
        where = self._read().text("deviceWhere") or ""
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

    # ---- the run ----

    @staticmethod
    def plan(device_day: bool = False) -> list[str]:
        names = ["preflight", "launch", "setup", "build", "home", "chat", "settings", "appearance", "working", "lite"]
        names += [f"turn-{name}" for name, _ in TURNS]
        return names + (["device_day"] if device_day else [])

    def run(self, device_day: bool = False) -> Run:
        run = Run(started=self.store.now(), folder=self.store.new_run(), app=self.app)
        self._run = run
        said = dict(TURNS)
        for name in self.plan(device_day):
            if name.startswith("turn-"):
                key = name[len("turn-"):]
                body: Callable[[Step], None] = (lambda step, key=key: self.turn(step, run, key, said[key]))
            else:
                method = getattr(self, name)
                body = (lambda step, method=method: method(step, run))
            try:
                step = self._step(run, name, body)
            except Stop as stop:
                run.stopped = str(stop)
                break
            if name == "setup" and step.verdict == FAIL:
                run.stopped = "Setup didn't finish, so the rest of the walk can't reach the app's tabs."
                break
        self._run = None
        self.store.prune()
        return run


def _mine(screen: Screen, said: str) -> int:
    """How many of their rows say `said`."""
    return sum(1 for e in screen.elements if (e.label or "").strip() == YOU + said)


def _replies_to(screen: Screen, said: str) -> list[str]:
    """Her finished rows ("Amika: <text>", the prefix taken off) after the newest row of theirs that says `said`, in
    screen order: her reply to this turn, whatever came before (a lazy list drops old rows, and her words may repeat
    an earlier reply's). The streaming draft is not a finished row."""
    rows = [e for e in screen.elements if e.label and e.identifier != "streamingDraft"]
    mine = [i for i, e in enumerate(rows) if (e.label or "").strip() == YOU + said]
    if not mine:
        return []
    after = rows[mine[-1] + 1:]
    out = []
    for e in after:
        label = e.label or ""
        if label.startswith(YOU):
            break
        if label.startswith(HER):
            out.append(label[len(HER):].strip())
    return out


def _draft(screen: Screen) -> str:
    e = screen.first("streamingDraft")
    return (e.label or "")[len(HER):].strip() if e is not None and e.label else ""
