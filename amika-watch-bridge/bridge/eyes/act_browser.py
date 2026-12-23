"""Her real browser for web-act (bridge/eyes/act.py): Playwright's Chromium on her own profile, one page kept open
between a job's steps, read through the accessibility tree (`aria_snapshot`) and acted on by role and name.

Playwright's objects belong to the thread that made them, and the tool host calls from wherever a turn runs, so
one worker thread owns the browser and every call is handed to it. The page closes by itself after IDLE_S with no
call (no window is left open behind her).

What leaves the browser goes through the layer's guard (`set_guard`): every request, a navigation or not, is
asked about before it is sent (Playwright's routing for every frame and worker, and the browser's own Fetch
interception for the page, which also sees each hop of a redirect), and with no guard set every request is stopped. Service workers are blocked (their
requests would not be asked about), a WebSocket is closed as it opens, a new tab or window is closed, downloads
are refused, and a page's own alert or "are you sure?" box is dismissed (Playwright's default): a page cannot
answer a question for the person.

A password field's value, and a field the page marks as a card or one-time code, is dropped here, before
anything else sees it. Nothing is logged.
"""
from __future__ import annotations

import json
import os
import queue
import re
import threading
from urllib.parse import urlsplit
from concurrent.futures import Future
from pathlib import Path
from typing import Any, Callable, Optional

from .act import TEXT_ROLES, BrowserGone, Guard, Node, Snap
from .browser import LOAD_TIMEOUT_MS, profile_dir

IDLE_S = 300.0
ACT_TIMEOUT_MS = 8000
SETTLE_MS = 3000
_LINE = re.compile(r'^(\s*)- (/?[\w-]+)(?: "((?:[^"\\]|\\.)*)")?((?: \[[^\]]*\])*)\s*(?::(?: (.*))?)?$')
_SECRET_AUTO = ("cc-number", "cc-csc", "cc-exp", "cc-exp-month", "cc-exp-year", "one-time-code", "new-password",
                "current-password")
_FIELD_ROLES = ("textbox", "searchbox", "spinbutton", "combobox")
FLUSH = "/.amika-web-act-asked-"  # a request of her own that never leaves: see `_flush`
FLUSH_MS = 1000
LINKS_ASKED = 80  # links asked about in one snapshot; one past that is not vouched for (a press)
_HANDLERS = ("click", "auxclick", "dblclick", "mousedown", "mouseup", "pointerdown", "pointerup", "touchstart",
             "touchend", "keydown", "keyup", "keypress")
# A plain same-site link, as far as the page itself shows: its place among the page's <a> elements, or -1.
_PLAIN_JS = """e => {
  if (e.tagName !== 'A' || !e.hasAttribute('href') || e.hasAttribute('target') || e.hasAttribute('download')) return -1;
  let u; try { u = new URL(e.href); } catch (x) { return -1; }
  if (!/^https?:$/.test(u.protocol) || u.hostname !== location.hostname) return -1;
  const on = ['onclick', 'onauxclick', 'ondblclick', 'onmousedown', 'onmouseup', 'onpointerdown', 'onpointerup',
              'ontouchstart', 'ontouchend', 'onkeydown', 'onkeyup', 'onkeypress'];
  for (let p = e; p && p.nodeType === 1; p = p.parentElement)
    for (const k of on) if (p[k] || p.hasAttribute(k)) return -1;
  return Array.prototype.indexOf.call(document.querySelectorAll('a'), e);
}"""


def _unquote(text: str) -> str:
    text = text.strip()
    if len(text) >= 2 and text[0] == text[-1] == '"':
        try:
            return str(json.loads(text))
        except ValueError:
            return text[1:-1]
    if len(text) >= 2 and text[0] == text[-1] == "'":
        return text[1:-1].replace("''", "'")
    return text


def parse_aria(snapshot: str) -> list[Node]:
    """Playwright's aria snapshot (YAML-like lines: `- role "name" [state]: text`) as flat nodes, in order. A list's
    choices (`option` lines under a `combobox`) become its `options`, the chosen one its value."""
    nodes: list[Node] = []
    counts: dict[tuple[str, str], int] = {}
    box: Optional[tuple[int, int]] = None  # (indent, index in nodes) of the combobox whose options follow
    for line in snapshot.splitlines():
        m = _LINE.match(line)
        if m is None:
            continue
        indent, role, name, states, text = len(m.group(1)), m.group(2), m.group(3), m.group(4) or "", m.group(5)
        if role.startswith("/"):
            continue  # a link's address, a placeholder: not hers to read
        name = _unquote(f'"{name}"') if name is not None else ""
        text = _unquote(text) if text else ""
        if box is not None and indent <= box[0]:
            box = None
        if role == "option" and box is not None:
            old = nodes[box[1]]
            label = name or text
            nodes[box[1]] = Node(old.role, old.name, label if "[selected]" in states else old.value, old.checked,
                                 old.disabled, (*old.options, label), old.kind, old.nth)
            continue
        checked = None
        if role in ("checkbox", "radio", "switch"):
            checked = "[checked]" in states or "[checked=true]" in states
        nth = counts.get((role, name), 0)
        counts[(role, name)] = nth + 1
        if role in TEXT_ROLES and role != "img" and not name:
            name, text = text, ""
        nodes.append(Node(role=role, name=name, value=text, checked=checked, disabled="[disabled]" in states, nth=nth))
        if role == "combobox":
            box = (indent, len(nodes) - 1)
    return nodes


class PlaywrightActBrowser:
    """`executable`: a Chromium to use in place of the one Playwright installed (tests on a machine that has one)."""

    def __init__(self, profile: Optional[Path] = None, headless: bool = False, executable: Optional[str] = None,
                 idle_s: float = IDLE_S):
        self.profile, self.headless, self.executable, self.idle_s = profile or profile_dir(), headless, executable, idle_s
        self._guard: Optional[Guard] = None
        self._jobs: "queue.Queue[tuple[Callable[[], Any], Future]]" = queue.Queue()
        self._thread: Optional[threading.Thread] = None
        self._start = threading.Lock()
        self._pw = self._ctx = self._page = self._cdp = None

    # ---- the worker thread ----

    def _call(self, job: Callable[[], Any]) -> Any:
        with self._start:
            if self._thread is None or not self._thread.is_alive():
                self._thread = threading.Thread(target=self._work, name="web-act-browser", daemon=True)
                self._thread.start()
        done: Future = Future()
        self._jobs.put((job, done))
        return done.result()

    def _work(self) -> None:
        while True:
            try:
                job, done = self._jobs.get(timeout=self.idle_s)
            except queue.Empty:
                self._shut()  # nobody used the page: close it, and wait for the next call
                job, done = self._jobs.get()
            try:
                done.set_result(job())
            except BaseException as exc:  # noqa: BLE001 - handed to the caller, whatever it is
                done.set_exception(exc)

    def _shut(self) -> None:
        for thing, stop in ((self._ctx, "close"), (self._pw, "stop")):
            try:
                if thing is not None:
                    getattr(thing, stop)()
            except Exception:  # noqa: BLE001, S110 - closing never fails the caller
                thing = None
        self._pw = self._ctx = self._page = self._cdp = None

    def _ok(self, url: str, method: str, main: bool) -> bool:
        if FLUSH in url:
            self._asked = url.rsplit("-", 1)[-1]
            return False  # hers, and stopped here: it never leaves the browser
        guard = self._guard
        try:
            return guard is not None and bool(guard(url, method, main))
        except Exception:  # noqa: BLE001 - a request that can't be judged does not leave
            return False

    def _route(self, route: Any) -> None:
        request = route.request
        try:
            main = request.is_navigation_request() and request.frame.parent_frame is None
        except Exception:  # noqa: BLE001
            main = True
        if self._ok(request.url, request.method, main):
            route.continue_()
        else:
            route.abort("aborted")

    def _paused(self, cdp: Any, frame: str, event: dict) -> None:
        """Every request of the page, each hop of a redirect included (Playwright's own routing is not asked about
        a redirect's next hop, so a page could be sent on to another host or into the local network)."""
        request = event.get("request", {})
        main = event.get("resourceType") == "Document" and event.get("frameId") == frame
        try:
            if self._ok(request.get("url", ""), request.get("method", "POST"), main):
                cdp.send("Fetch.continueRequest", {"requestId": event["requestId"]})
            else:
                cdp.send("Fetch.failRequest", {"requestId": event["requestId"], "errorReason": "Aborted"})
        except Exception:  # noqa: BLE001, S110 - the request is gone already (the page closed under it)
            return

    def _open(self) -> Any:
        if self._page is not None:
            return self._page
        try:
            from playwright.sync_api import sync_playwright
        except ImportError as exc:
            raise BrowserGone("Playwright is not installed: run setup-mac.sh --browser on") from exc
        self.profile.mkdir(parents=True, exist_ok=True)
        os.chmod(self.profile, 0o700)
        self._pw = sync_playwright().start()
        try:
            self._ctx = self._pw.chromium.launch_persistent_context(
                str(self.profile), headless=self.headless, viewport={"width": 1280, "height": 900},
                accept_downloads=False, service_workers="block",
                **({"executable_path": self.executable} if self.executable else {}))
            self._ctx.route("**/*", self._route)
            self._ctx.route_web_socket("**/*", lambda ws: ws.close())
            self._page = self._ctx.pages[0] if self._ctx.pages else self._ctx.new_page()
            main = self._page
            cdp = self._ctx.new_cdp_session(main)
            frame = cdp.send("Page.getFrameTree")["frameTree"]["frame"]["id"]
            cdp.on("Fetch.requestPaused", lambda event: self._paused(cdp, frame, event))
            cdp.send("Fetch.enable", {"patterns": [{"urlPattern": "*", "requestStage": "Request"}]})
            self._cdp = cdp
            self._ctx.on("page", lambda p: p.close() if p is not main else None)
        except Exception as exc:
            self._shut()
            raise BrowserGone("her browser could not start") from exc
        return self._page

    def _settle(self, page: Any) -> None:
        for state, ms in (("domcontentloaded", ACT_TIMEOUT_MS), ("networkidle", SETTLE_MS)):
            try:
                page.wait_for_load_state(state, timeout=ms)
            except Exception:  # noqa: BLE001 - a busy page never goes idle; what loaded is read
                return

    def _locator(self, node: Node) -> Any:
        if self._page is None:
            raise BrowserGone("no page")
        return self._page.get_by_role(node.role, name=node.name, exact=True).nth(node.nth)

    def _flush(self) -> None:
        """Waits until everything the page asked to send during the step just taken has been judged. A field or a
        list can save by itself from the page's own script, and the browser tells of that request a moment after
        the step returns; a request of her own is sent after it and stopped here, and once that one has been
        asked about, every earlier one has been. Bounded: a page that forbids it costs FLUSH_MS and nothing else."""
        page = self._page
        if page is None:
            return
        self._n = getattr(self, "_n", 0) + 1
        want = str(self._n)
        try:
            page.evaluate("u => { try { fetch(u).catch(() => {}); } catch (e) {} }", FLUSH + want)
            waited = 0
            while getattr(self, "_asked", "") != want and waited < FLUSH_MS:
                page.wait_for_timeout(10)
                waited += 10
        except Exception:  # noqa: BLE001, S110 - the page went away under it: nothing more to wait for
            return

    def _plain(self, node: Node) -> bool:
        """A link the browser vouches for as plain (act.Node.plain): what the page itself shows, and no handler of
        its own in the browser's list of the element's listeners. Anything that can't be asked is not plain. A
        handler a page keeps on the whole document (as many frameworks do) is not seen here: what it can send is
        still only a GET inside the site, as following the link is."""
        try:
            at = self._locator(node).evaluate(_PLAIN_JS, timeout=2000)
            if not isinstance(at, int) or at < 0 or self._cdp is None:
                return False
            found = self._cdp.send("Runtime.evaluate", {"expression": f"document.querySelectorAll('a')[{at}]",
                                                        "objectGroup": "web-act"})
            listeners = self._cdp.send("DOMDebugger.getEventListeners",
                                       {"objectId": found["result"]["objectId"], "depth": 0}).get("listeners", [])
            return not any(entry.get("type") in _HANDLERS for entry in listeners)
        except Exception:  # noqa: BLE001 - a link that can't be asked about is a press
            return False

    # ---- ActBrowser ----

    def set_guard(self, guard: Optional[Guard]) -> None:
        self._guard = guard

    def goto(self, url: str) -> None:
        def job() -> None:
            page = self._open()
            try:
                page.goto(url, wait_until="domcontentloaded", timeout=LOAD_TIMEOUT_MS)
            except Exception as exc:
                raise BrowserGone("the page did not open") from exc
            self._settle(page)
        self._call(job)

    def snapshot(self) -> Snap:
        def job() -> Snap:
            if self._page is None:
                raise BrowserGone("no page")
            page = self._page
            nodes = parse_aria(page.locator("body").aria_snapshot(timeout=ACT_TIMEOUT_MS))
            links = 0
            for i, node in enumerate(nodes):
                if node.role == "link" and links < LINKS_ASKED:
                    links += 1
                    if self._plain(node):
                        nodes[i] = Node(node.role, node.name, node.value, node.checked, node.disabled, node.options,
                                        node.kind, node.nth, True)
                    continue
                if node.role not in _FIELD_ROLES:
                    continue
                try:
                    kind, auto = self._locator(node).evaluate(
                        "e => [e.type || '', (e.getAttribute('autocomplete') || '').toLowerCase()]", timeout=2000)
                except Exception:  # noqa: BLE001 - a field that can't be asked is treated as a secret
                    kind, auto = "", "one-time-code"
                secret = "password" if kind == "password" else ("secret" if auto in _SECRET_AUTO else "")
                if secret:
                    nodes[i] = Node(node.role, node.name, "", node.checked, node.disabled, node.options, secret,
                                    node.nth)
            if self._cdp is not None:
                try:
                    self._cdp.send("Runtime.releaseObjectGroup", {"objectGroup": "web-act"})
                except Exception:  # noqa: BLE001, S110 - nothing held is nothing to let go
                    links = 0
            return Snap(page.url, page.title(), nodes)
        return self._call(job)

    def click(self, node: Node) -> None:
        def job() -> None:
            self._locator(node).click(timeout=ACT_TIMEOUT_MS)
            self._settle(self._page)
            self._flush()  # what the page's own script sent on this click is judged while the press still stands
        self._call(job)

    def fill(self, node: Node, text: str) -> None:
        def job() -> None:
            self._locator(node).fill(text, timeout=ACT_TIMEOUT_MS)
            self._flush()
        self._call(job)

    def select(self, node: Node, option: str) -> None:
        def job() -> None:
            self._locator(node).select_option(label=option, timeout=ACT_TIMEOUT_MS)
            self._flush()  # a list that saves by itself has asked to send by now, and was stopped
        self._call(job)

    def back(self) -> None:
        def job() -> None:
            if self._page is None:
                raise BrowserGone("no page")
            self._page.go_back(wait_until="domcontentloaded", timeout=LOAD_TIMEOUT_MS)
            self._settle(self._page)
        self._call(job)

    def forget(self) -> None:
        """Cookies, and the open page's own storage, dropped (asked for before a page she typed on is left)."""
        def job() -> None:
            if self._ctx is None:
                return
            try:
                self._ctx.clear_cookies()
                if self._page is not None:
                    parts = urlsplit(self._page.url)
                    if parts.scheme in ("http", "https") and parts.netloc:
                        cdp = self._ctx.new_cdp_session(self._page)
                        cdp.send("Storage.clearDataForOrigin",
                                 {"origin": f"{parts.scheme}://{parts.netloc}", "storageTypes": "all"})
                        cdp.detach()
            except Exception:  # noqa: BLE001, S110 - forgetting never fails the caller
                return
        if self._thread is not None and self._thread.is_alive():
            self._call(job)

    def close(self) -> None:
        if self._thread is not None and self._thread.is_alive():
            self._call(self._shut)
