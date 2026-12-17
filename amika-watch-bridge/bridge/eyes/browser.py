"""Her own browser on the Mac, logged in by the person, behind one small interface (`SiteBrowser`).

The real one is Playwright's Chromium with a persistent profile in ~/Library/Application Support/Amika/browser: the
person opens it once (`python -m bridge.eyes login`), signs in to their sites in that window themselves (X,
Reddit, YouTube, news), and closes it. Their passwords are typed into the sites, never into Amika; the
cookies stay in that folder on the Mac, outside git, logs and backups, and Delete All leaves it alone (it is the
person's own sign-in; `python -m bridge.eyes logout` removes it).

Low volume by design (`Pace`): a page is read only on the person's request or a schedule they set, at most once per
site per MIN_GAP and DAILY_CAP times a day; there is no polling loop anywhere here. Automating a site may be against
its rules (docs/KNOWN_ISSUES.md); read-only and rare keeps the risk low.

Tests use FakeBrowser (saved made-up HTML). Playwright is optional: installed by setup-mac.sh --browser on.
"""
from __future__ import annotations

import asyncio
import os
import sys
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from pathlib import Path
from typing import Callable, Optional, Protocol

MIN_GAP = timedelta(seconds=60)
DAILY_CAP = 40
LOAD_TIMEOUT_MS = 20_000


def default_profile(env=os.environ) -> Path:
    """Where her profile lives when nothing overrides it: the one folder `logout` may remove."""
    home = Path(env.get("HOME") or Path.home())
    if sys.platform == "darwin":
        return home / "Library" / "Application Support" / "Amika" / "browser"
    return Path(env.get("XDG_DATA_HOME") or home / ".local" / "share") / "Amika" / "browser"


def profile_dir(env=os.environ) -> Path:
    if env.get("AMIKA_BROWSER_PROFILE"):
        return Path(env["AMIKA_BROWSER_PROFILE"]).expanduser()
    return default_profile(env)


def removable(path: Path, env=os.environ) -> bool:
    """`logout` removes only her own profile folder at its expected place: never a folder an override names, a
    symlink, or anything else (a mistyped AMIKA_BROWSER_PROFILE must never delete the person's own files)."""
    expected = default_profile(env)
    try:
        return (not path.is_symlink() and path.is_dir() and path.resolve() == expected.resolve()
                and path.resolve().parent.name == "Amika")
    except OSError:
        return False


class BrowserUnavailable(Exception):
    """Playwright is not installed, or its browser could not start."""


class TooSoon(Exception):
    """The site was read a moment ago, or enough times today."""


@dataclass
class Sent:
    """What a write did, as the browser saw it: `done` only when the site showed it sent; else `detail` says why
    ("not confirmed": send was pressed and never seen to go; "unsupported": no way to send there)."""
    done: bool
    detail: str = ""


class SiteBrowser(Protocol):
    async def page_html(self, url: str) -> str: ...

    async def send(self, site: str, kind: str, text: str, target: str) -> Sent: ...


@dataclass
class Pace:
    """At most one read per site per MIN_GAP, DAILY_CAP a day. `now` is injected (tests never read the clock)."""
    now: Callable[[], datetime]
    min_gap: timedelta = MIN_GAP
    daily_cap: int = DAILY_CAP
    last: dict[str, datetime] = field(default_factory=dict)
    day: dict[str, tuple[str, int]] = field(default_factory=dict)

    def take(self, site: str) -> None:
        at = self.now()
        before = self.last.get(site)
        if before is not None and at - before < self.min_gap:
            raise TooSoon(site)
        stamp = at.date().isoformat()
        day, count = self.day.get(site, (stamp, 0))
        if day != stamp:
            count = 0
        if count >= self.daily_cap:
            raise TooSoon(site)
        self.last[site] = at
        self.day[site] = (stamp, count + 1)


class FakeBrowser:
    """Saved pages by URL (or URL prefix); sends recorded, never made."""

    def __init__(self, pages: dict[str, str], send_result: Optional[Sent] = None):
        self.pages = pages
        self.visited: list[str] = []
        self.sent: list[tuple[str, str, str, str]] = []
        self.send_result = send_result or Sent(done=False, detail="not confirmed")

    async def page_html(self, url: str) -> str:
        self.visited.append(url)
        if url in self.pages:
            return self.pages[url]
        for prefix, html in self.pages.items():
            if url.startswith(prefix):
                return html
        raise BrowserUnavailable("no saved page for " + url)

    async def send(self, site: str, kind: str, text: str, target: str) -> Sent:
        self.sent.append((site, kind, text, target))
        return self.send_result


# The site's own "write" pages, prefilled; the person's sign-in carries it. X's intent page is its public share link.
# Only sites where she can see the post go (SEND_BUTTON) are here: a composer left open for the person would be a
# browser window nobody closes, so Reddit waits (docs/KNOWN_ISSUES.md).
COMPOSE = {
    ("x", "post"): "https://x.com/intent/post?text={text}",
    ("x", "reply"): "https://x.com/intent/post?in_reply_to={target}&text={text}",
}
# The button that sends on a compose page, and what shows that it went (the composer gone).
SEND_BUTTON = {"x": '[data-testid="tweetButton"]'}


class PlaywrightBrowser:  # pragma: no cover - needs Playwright and a display; FakeBrowser stands in for it in tests
    def __init__(self, profile: Optional[Path] = None, headless: bool = True):
        self.profile = profile or profile_dir()
        self.headless = headless
        self._lock = asyncio.Lock()

    async def _context(self, headless: bool):
        try:
            from playwright.async_api import async_playwright
        except ImportError as exc:
            raise BrowserUnavailable("Playwright is not installed: run setup-mac.sh --browser on") from exc
        self.profile.mkdir(parents=True, exist_ok=True)
        os.chmod(self.profile, 0o700)
        pw = await async_playwright().start()
        try:
            ctx = await pw.chromium.launch_persistent_context(str(self.profile), headless=headless,
                                                              viewport={"width": 1280, "height": 900})
        except Exception as exc:
            await pw.stop()
            raise BrowserUnavailable("her browser could not start") from exc
        return pw, ctx

    async def page_html(self, url: str) -> str:
        async with self._lock:
            pw, ctx = await self._context(self.headless)
            try:
                page = ctx.pages[0] if ctx.pages else await ctx.new_page()
                await page.goto(url, wait_until="domcontentloaded", timeout=LOAD_TIMEOUT_MS)
                try:
                    await page.wait_for_load_state("networkidle", timeout=6000)
                except Exception:  # noqa: BLE001 - busy pages never go idle; what loaded is read
                    await asyncio.sleep(0)
                return await page.content()
            finally:
                await ctx.close()
                await pw.stop()

    async def send(self, site: str, kind: str, text: str, target: str) -> Sent:
        from urllib.parse import quote
        template = COMPOSE.get((site, kind))
        if template is None:
            return Sent(done=False, detail="unsupported")
        url = template.format(text=quote(text), target=quote(target or ""))
        async with self._lock:
            pw, ctx = await self._context(False)  # a visible window: the person sees what she sends
            try:
                page = ctx.pages[0] if ctx.pages else await ctx.new_page()
                await page.goto(url, wait_until="domcontentloaded", timeout=LOAD_TIMEOUT_MS)
                button = SEND_BUTTON.get(site)
                if button is None:
                    return Sent(done=False, detail="unsupported")
                try:
                    await page.click(button, timeout=8000)
                    await page.wait_for_selector(button, state="detached", timeout=10_000)
                except Exception:  # noqa: BLE001 - not seen to go: never called sent
                    return Sent(done=False, detail="not confirmed")
                return Sent(done=True)
            finally:  # closed whatever happened: no window or browser outlives the call
                await ctx.close()
                await pw.stop()

    async def open_for_login(self, url: str = "about:blank") -> None:
        """A visible window on her profile for the person to sign in; returns when they close it."""
        pw, ctx = await self._context(False)
        try:
            page = ctx.pages[0] if ctx.pages else await ctx.new_page()
            await page.goto(url)
            closed = asyncio.Event()
            ctx.on("close", lambda *_: closed.set())
            await closed.wait()
        finally:
            await pw.stop()
