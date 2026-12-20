"""A made-up iPhone for the device walk's tests: screens built from made-up elements and made-up screenshots.
Nothing here comes from a real phone. Knobs make each check fail on purpose."""
from __future__ import annotations

import io
from dataclasses import dataclass, field
from pathlib import Path
from typing import Optional

from .driver import Doctor, DriverError, Element, Rect, Screen

W, H, SCALE = 440.0, 956.0, 3
FACE = Rect(120, 200, 200, 200)
APP = "com.example.madeup.amikawatch"
SETUP = (  # (heading, the buttons on it), as AmikaPhone/Onboarding shows them
    ("Meet Amika on your wrist", ("onboardingNext",)),
    ("Before we start", ("onboardingAgree",)),
    ("Her mind", ("onboardingMindDownload", "onboardingMindLater")),
    ("Notifications", ("onboardingAllow", "onboardingDemo")),
    ("Microphone", ("onboardingAllow", "onboardingDemo")),
    ("Your Apple Watch", ("onboardingNext", "onboardingDemo")),
    ("Your Mac (optional)", ("onboardingAddMac", "onboardingJustPhone", "onboardingDemo")),
    ("Try her out", ("onboardingNext",)),
    ("Your helpline country", ("onboardingNext", "onboardingSkip")),
    ("Pick your defaults", ("onboardingFinish",)),
)
PROMPTS = {
    "notifications": "“Amika” Would Like to Send You Notifications",
    "microphone": "“Amika” Would Like to Access the Microphone",
    "speech": "“Amika” Would Like to Access Speech Recognition",
    "location": "Allow “Amika” to use your location?",
    "contacts": "“Amika” Would Like to Access Your Contacts",
}
REPLIES = {
    "hi": "Hi! It's good to hear from you.",
    "remind me to drink water in 10 minutes": "Okay. I'll remind you at 3:10 to drink water.",
    "what can you do?": "I can talk with you, remember what matters, and set reminders.",
}


@dataclass
class FakePhone:
    lite_line: str = "Lite Amika is ready on this iPhone."
    banner: Optional[str] = None          # an error identifier shown on every screen
    face_flat: bool = False               # her face's area is one flat colour in the screenshot
    face_missing: bool = False
    text_off_edge: bool = False
    fresh: bool = False                   # first-run setup shows at launch
    setup_stuck_at: Optional[int] = None  # setup's step (0-based) with no way forward the walk may take
    demo: bool = False                    # the demo-mode banner shows
    reply_after_reads: int = 2            # reads after Send before her words start; -1 never
    draft_reads: int = 1                  # reads her words stream (streamingDraft) before the row is finished
    replies: dict = field(default_factory=lambda: dict(REPLIES))
    working_page: bool = False            # the build has an "Is she working?" page (in About & Debug)
    build_row: str = "iPhone and Watch app, 1.4 (52)"
    doctor_failing: tuple = ()
    locked_at: Optional[str] = None       # an iph verb that answers "phone_locked" (e.g. "launch", "tap")
    call_at: Optional[str] = None         # an iph verb refused because a call is in progress
    front: str = APP                      # the app in front after a launch
    prompt_on: dict = field(default_factory=dict)  # a tap selector -> the prompt kind it raises (PROMPTS)
    device_day_after_reads: int = 3
    where: str = "Measured on: this iPhone"
    fail_tap: Optional[str] = None        # a selector that iph cannot find
    screen: str = "off"
    calls: list = field(default_factory=list)
    typed: list = field(default_factory=list)
    chat: list = field(default_factory=list)  # ("You"|"Amika", text)
    prompt: Optional[str] = None
    _setup_step: int = 0
    _pending: Optional[str] = None
    _since_send: int = -1
    _since_run: int = -1
    _field: str = ""

    # ---- the driver ----

    def _guard(self, verb):
        if self.locked_at == verb:
            raise DriverError("made-up: locked", "phone_locked")
        if self.call_at == verb:
            raise DriverError("made-up: call", "call_in_progress")

    def doctor(self):
        self.calls.append(("doctor",))
        self._guard("doctor")
        failing = tuple(self.doctor_failing)
        return Doctor(ready=not failing, failing=failing, statuses=(("pairing", "ok"),))

    def launch(self, app, restart=True, args=()):
        self.calls.append(("launch", app, restart))
        self._guard("launch")
        self.screen = "setup" if self.fresh else "home"
        if self.fresh:
            self._setup_step = 0

    def tap(self, selector):
        self.calls.append(("tap", selector))
        self._guard("tap")
        if self.fail_tap and selector == self.fail_tap:
            raise DriverError("made-up not found", "not_found")
        if self.prompt is not None:
            if selector in ('role=button label="Allow"', 'role=button label="Don\'t Allow"'):
                self.prompt = None
                return
            raise DriverError("made-up: an alert is in the way", "not_found")
        if selector.startswith("role=tab"):
            raise DriverError("made-up: tabs read as buttons here", "not_found")
        if self.screen == "setup":
            return self._setup_tap(selector)
        tabs = {'role=button label="Amika"': "home", 'role=button label="Chat"': "chat",
                'role=button label="Settings"': "settings"}
        moves = {"id=settingsGroup.mind": "mind", "id=settingsGroup.about": "about",
                 "id=settingsGroup.appearance": "appearance", "id=debugInfoLink": "debug",
                 "id=labLink": "lab", "id=deviceDayLink": "device_day"}
        if selector in tabs:
            self.screen = tabs[selector]
        elif selector in moves and moves[selector] in self._reachable():
            self.screen = moves[selector]
        elif selector == 'label~="Is she working"' and self.working_page and self.screen == "about":
            self.screen = "working"
        elif selector == "id=chatInput" and self.screen == "chat":
            self._field = ""
        elif selector == "id=chatSend" and self.screen == "chat":
            self.chat.append(("You", self._field))
            self._pending, self._since_send = self._field, 0
        elif selector == "id=deviceRunStart" and self.screen == "device_day":
            self._since_run = 0
        else:
            raise DriverError(f"made-up: nothing matches {selector}", "not_found")
        if selector in self.prompt_on:
            self.prompt = self.prompt_on[selector]

    def _reachable(self) -> set:
        return {"settings": {"mind", "about", "appearance"}, "about": {"debug", "lab"},
                "lab": {"device_day"}}.get(self.screen, set())

    def _setup_tap(self, selector):
        heading, buttons = SETUP[self._setup_step]
        wanted = selector[len("id="):] if selector.startswith("id=") else None
        if wanted not in buttons or self.setup_stuck_at == self._setup_step:
            raise DriverError(f"made-up: {selector} isn't on {heading}", "not_found")
        if wanted in ("onboardingMindDownload", "onboardingAddMac", "onboardingDemo"):
            raise AssertionError(f"the walk tapped {wanted}")
        if heading == "Notifications":
            self.prompt = "notifications"
        self._setup_step += 1
        if self._setup_step >= len(SETUP):
            self.fresh, self.screen = False, "home"

    def type(self, text, submit=False):
        self.calls.append(("type", text))
        self._guard("type")
        self.typed.append(text)
        self._field += text

    def scroll_to(self, selector, max_steps=6):
        self.calls.append(("scroll", selector))
        self._guard("scroll")

    def read(self) -> Screen:
        self.calls.append(("read",))
        self._guard("read")
        if self._since_send >= 0:
            self._since_send += 1
            if self.reply_after_reads >= 0 and self._since_send > self.reply_after_reads + self.draft_reads:
                self.chat.append(("Amika", self.replies.get(self._pending or "", "Made-up words.")))
                self._since_send, self._pending = -1, None
        if self._since_run >= 0:
            self._since_run += 1
        return Screen(W, H, self.front, self._elements())

    def screenshot(self, path: Path):
        self.calls.append(("screenshot",))
        self._guard("screenshot")
        path.write_bytes(self.png())

    # ---- what each screen holds ----

    def _elements(self) -> list:
        els = []
        if self.screen != "setup":
            els += [Element("button", label="Amika", frame=Rect(0, 900, 88, 50)),
                    Element("button", label="Chat", frame=Rect(88, 900, 88, 50)),
                    Element("button", label="Settings", frame=Rect(352, 900, 88, 50))]
        if self.banner:
            els.append(Element("text", identifier=self.banner, label="Made-up problem line", frame=Rect(10, 60, 420, 30)))
        if self.demo:
            els.append(Element("text", identifier="demoModeBanner", label="Demo Mode", frame=Rect(10, 100, 420, 30)))
        if self.screen == "setup":
            heading, buttons = SETUP[self._setup_step]
            els.append(Element("header", identifier="onboardingTitle", label=heading, frame=Rect(20, 100, 400, 40)))
            els.append(Element("text", identifier="onboardingProgress", label=f"Step {self._setup_step + 1} of {len(SETUP)}",
                               frame=Rect(20, 60, 400, 30)))
            if self.setup_stuck_at != self._setup_step:
                for i, b in enumerate(buttons):
                    els.append(Element("button", identifier=b, label=b, frame=Rect(20, 700 + 50 * i, 400, 44)))
        elif self.screen == "home":
            if not self.face_missing:
                els.append(Element("image", identifier="amikaFace", label="Amika", frame=FACE))
            els.append(Element("text", identifier="homeHerLine", label="Hi. I'm here.", frame=Rect(20, 430, 400, 30)))
            els.append(Element("text_field", identifier="homeInput", frame=Rect(20, 820, 340, 40)))
        elif self.screen == "chat":
            y = 120
            for who, text in self.chat[-12:]:
                els.append(Element("text", label=f"{who}: {text}", frame=Rect(20, y, 400, 30)))
                y += 34
            if self._since_send > self.reply_after_reads >= 0:
                els.append(Element("text", identifier="streamingDraft", label="Amika: Made-up first words",
                                   frame=Rect(20, y, 400, 30)))
            els.append(Element("text_field", identifier="chatInput", frame=Rect(20, 820, 340, 40)))
            els.append(Element("button", identifier="chatSend", label="Send", frame=Rect(370, 820, 50, 40)))
        elif self.screen == "settings":
            els.append(Element("button", identifier="settingsSetup", label="Setup", frame=Rect(20, 70, 400, 44)))
            for i, g in enumerate(("bridge", "hourly", "voice", "mind", "privacy", "appearance", "about")):
                els.append(Element("button", identifier=f"settingsGroup.{g}", label=g.title(),
                                   frame=Rect(20, 120 + 50 * i, 400, 44)))
        elif self.screen == "appearance":
            els.append(Element("button", identifier="themePicker", label="Theme", frame=Rect(20, 120, 400, 44)))
        elif self.screen == "about":
            els.append(Element("button", identifier="debugInfoLink", label="Debug Info", frame=Rect(20, 120, 400, 44)))
            els.append(Element("button", identifier="labLink", label="Lab", frame=Rect(20, 170, 400, 44)))
            if self.working_page:
                els.append(Element("button", label="Is she working?", frame=Rect(20, 220, 400, 44)))
        elif self.screen == "working":
            els.append(Element("text", label="She's working: made-up line.", frame=Rect(20, 120, 400, 40)))
        elif self.screen == "debug":
            els.append(Element("text", label=self.build_row, frame=Rect(20, 120, 400, 40)))
        elif self.screen == "mind":
            els.append(Element("text", label=self.lite_line, frame=Rect(20, 300, 400, 40)))
            els.append(Element("switch", identifier="liteBargeIn", label="Stop her when I talk", frame=Rect(20, 360, 400, 44)))
        elif self.screen == "device_day":
            els.append(Element("text", identifier="deviceWhere", label=self.where, frame=Rect(20, 120, 400, 30)))
            done = self._since_run >= 0 and self._since_run > self.device_day_after_reads >= 0
            els.append(Element("text", identifier="deviceRunProgress",
                               label="Last run: 10 turns" if done else "Running...", frame=Rect(20, 160, 400, 30)))
            if done:
                els.append(Element("text", identifier="deviceReport", label="first_sound_script p50=1.2 p95=1.9",
                                   frame=Rect(20, 200, 400, 300)))
        if self.text_off_edge:
            els.append(Element("text", label="A made-up line far too wide", frame=Rect(30, 600, 600, 30)))
        if self.prompt is not None:
            els += [Element("text", label=PROMPTS[self.prompt], frame=Rect(40, 380, 360, 60)),
                    Element("button", label="Don't Allow", frame=Rect(40, 460, 170, 44)),
                    Element("button", label="Allow", frame=Rect(230, 460, 170, 44))]
        return els

    def png(self) -> bytes:
        from PIL import Image, ImageDraw
        image = Image.new("RGB", (int(W * SCALE), int(H * SCALE)), (246, 240, 232))
        if self.screen == "home" and not self.face_flat and not self.face_missing:
            draw = ImageDraw.Draw(image)
            x, y, s = FACE.x * SCALE, FACE.y * SCALE, FACE.w * SCALE
            draw.ellipse((x, y, x + s, y + s), fill=(250, 214, 180), outline=(60, 40, 30), width=8)
            draw.ellipse((x + s * 0.28, y + s * 0.38, x + s * 0.38, y + s * 0.5), fill=(40, 30, 30))
            draw.ellipse((x + s * 0.62, y + s * 0.38, x + s * 0.72, y + s * 0.5), fill=(40, 30, 30))
            draw.arc((x + s * 0.3, y + s * 0.5, x + s * 0.7, y + s * 0.8), 20, 160, fill=(150, 60, 60), width=10)
        out = io.BytesIO()
        image.save(out, "PNG")
        return out.getvalue()
