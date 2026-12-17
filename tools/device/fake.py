"""A made-up iPhone for the device check's tests: screens built from made-up elements and made-up screenshots.
Nothing here comes from a real phone. Knobs make each check fail on purpose."""
from __future__ import annotations

import io
from dataclasses import dataclass, field
from pathlib import Path
from typing import Optional

from .driver import DriverError, Element, Rect, Screen

W, H, SCALE = 440.0, 956.0, 3
FACE = Rect(120, 200, 200, 200)


@dataclass
class FakePhone:
    watch_line: str = "Connected."
    lite_line: str = "Lite Amika is ready on this iPhone."
    banner: Optional[str] = None          # an error identifier shown on every screen
    face_flat: bool = False               # her face's area is one flat colour in the screenshot
    face_missing: bool = False
    text_off_edge: bool = False
    answer_after_reads: int = 2           # reads after Send before her line shows; -1 never
    device_day_after_reads: int = 3
    where: str = "Measured on: this iPhone"
    fail_tap: Optional[str] = None        # a selector that iph cannot find
    screen: str = "off"
    calls: list[tuple] = field(default_factory=list)
    typed: list[str] = field(default_factory=list)
    _since_send: int = -1
    _since_run: int = -1
    _her_lines: list[str] = field(default_factory=lambda: ["Hi. I'm here."])

    # ---- the driver ----

    def launch(self, app, restart=True, args=()):
        self.calls.append(("launch", app, restart))
        self.screen = "home"

    def tap(self, selector):
        self.calls.append(("tap", selector))
        if self.fail_tap and selector == self.fail_tap:
            raise DriverError("made-up not found", "not_found")
        if selector.startswith("role=tab"):
            raise DriverError("made-up: tabs read as buttons here", "not_found")
        moves = {'role=button label="Amika"': "home", 'role=button label="Settings"': "settings",
                 "id=settingsSetup": "setup", "id=settingsGroup.mind": "mind", "id=settingsGroup.about": "about",
                 "id=labLink": "lab", "id=deviceDayLink": "device_day"}
        if selector in moves:
            self.screen = moves[selector]
        elif selector == "id=homeSend":
            self._since_send = 0
        elif selector == "id=deviceRunStart":
            self._since_run = 0
        elif selector != "id=homeInput":
            raise DriverError(f"made-up: nothing matches {selector}", "not_found")

    def type(self, text, submit=False):
        self.calls.append(("type", text))
        self.typed.append(text)

    def scroll_to(self, identifier, max_steps=6):
        self.calls.append(("scroll", identifier))

    def read(self) -> Screen:
        self.calls.append(("read",))
        if self._since_send >= 0:
            self._since_send += 1
            if self.answer_after_reads >= 0 and self._since_send > self.answer_after_reads:
                self._her_lines.append("It's a made-up quarter past three.")
                self._since_send = -1
        if self._since_run >= 0:
            self._since_run += 1
        return Screen(W, H, "com.example.madeup.amikawatch", self._elements())

    def screenshot(self, path: Path):
        self.calls.append(("screenshot",))
        path.write_bytes(self.png())

    # ---- what each screen holds ----

    def _elements(self) -> list[Element]:
        els = [Element("button", label="Amika", frame=Rect(0, 900, 88, 50)),
               Element("button", label="Settings", frame=Rect(352, 900, 88, 50))]
        if self.banner:
            els.append(Element("text", identifier=self.banner, label="Made-up problem line", frame=Rect(10, 60, 420, 30)))
        if self.screen == "home":
            if not self.face_missing:
                els.append(Element("image", identifier="amikaFace", label="Amika", frame=FACE))
            for i, line in enumerate(self._her_lines):
                els.append(Element("text", identifier="homeHerLine", label=line, frame=Rect(20, 430 + 40 * i, 400, 30)))
            els.append(Element("text_field", identifier="homeInput", frame=Rect(20, 820, 340, 40)))
            els.append(Element("button", identifier="homeSend", label="Send", frame=Rect(370, 820, 50, 40)))
        elif self.screen == "settings":
            for i, g in enumerate(("bridge", "hourly", "voice", "mind", "privacy", "appearance", "about")):
                els.append(Element("button", identifier=f"settingsGroup.{g}", label=g.title(),
                                   frame=Rect(20, 120 + 50 * i, 400, 44)))
            els.append(Element("button", identifier="settingsSetup", label="Setup", frame=Rect(20, 500, 400, 44)))
        elif self.screen == "setup":
            els.append(Element("text", identifier="setupLine-watch", label=self.watch_line, frame=Rect(20, 200, 400, 40)))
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
