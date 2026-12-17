# Web-eyes: search, pages, the person's sites, what they've been looking for, the news

Amika's eyes on the web, on the person's Mac, free (R-001), as tools in the Bridge (`amika-watch-bridge/bridge/eyes/`).
The brief: docs/briefs/web-eyes.md. Each tool has the shape the mac-hands tool host lists over the Model Context
Protocol (`bridge/hands/`): a name, a JSON schema for its arguments, the AGENT.md id that gates it, and a run function
(`bridge/eyes/tool.py`, `Tool.listing()` gives the MCP `tools/list` entry). `bridge/eyes/hands_tools.py` registers
the same tools in mac-hands' host (`bridge.hands.Registry`) under MCP names (`web_search`, `social_post`, ...) with
their AGENT.md ids as `policy`, so the host's MCP server and her brain list and run them under its floors too.

| Tool | AGENT.md default | What it does | Where it reads |
|---|---|---|---|
| `web.search` | on | Titles, links and snippets | A local SearXNG (127.0.0.1), else DuckDuckGo's HTML page |
| `web.read` | on | A page's main text, readability-style, capped at 6,000 characters | The page (public addresses only) |
| `social.trending` | on | What's trending on X, Reddit or YouTube | Her signed-in browser |
| `social.feed` | on | The top of their feed or notifications, summarized | Her signed-in browser |
| `social.search` | on | Search one site (X, Reddit, YouTube) | Her signed-in browser |
| `social.post` | ask first, always | Post or reply on X (or open a Reddit post filled in) | Her signed-in browser, visible window |
| `history.recent` | ask first | Their recent searches and pages, by topic | Safari's and Chrome's history on the Mac (a read-only copy) |
| `news.today` | on | Top news and today's trending searches for their country | Public RSS: Google News, Google Trends, BBC World |

Instagram, which the brief names, is held back: the repository's spec guard (`check_guards.py` non_goals, spec
16.16, "DM sources are v2") refuses its name in the Bridge's code. Adding it is the lead's call (docs/KNOWN_ISSUES.md).

Settings on the Mac shows every one of them (amika-brain `agent_policy.ENFORCED["mac"]`): on, ask first or off.

## Asking her

A closed grammar (`bridge/eyes/grammar.py`): the whole turn must be one of its shapes, else it is talk for her brain.

- "Look for …", "find me …", "search the web for …" → `web.search`; "read the first result", "read https://…" → `web.read`
- "What's trending on X / Reddit / YouTube", "what's trending" → `social.trending`
- "What's on my Reddit feed", "check my X notifications" → `social.feed`
- "Search Reddit for …", "look up … on YouTube" → `social.search`
- "Post on X: …", "tweet …", "reply to https://x.com/…/status/… with …" → `social.post` (a preview, then their yes)
- "What have I been looking for lately?" → `history.recent` (asks first)
- "What's going on today", "tell me the news" → `news.today`

On `/talk` and `/talk/stream` the Bridge answers these itself, after the crisis screening's verdict (as it does for a
reminder). Her line says where it came from; the links ride on the reply as `eyes` for the iPhone to show. Routes:

    GET  /eyes/tools    the MCP-shaped listing, each tool's gate now
    POST /eyes/call     {"session_id", "tool", "arguments", "turn"}  (turn: the person's own words that asked)
    POST /eyes/answer   {"session_id", "text"}  (the person's next turn after an ask)

## Floors

- **Untrusted data.** Every title, snippet, post and paragraph read is cleaned and capped; a line that reads like
  orders to an AI ("ignore previous instructions", "Amika, post …", "edit your soul") reaches her as "(not shown: it
  reads like orders to an AI)" (`bridge/eyes/untrusted.py`, on top of `bridge/sanitize.py`). The floor that holds when
  that misses is structural: only the person's own turn starts a call or answers a held one (`origin="person"`), so a
  page can never post, buy, message or edit her soul or memory.
- **Ask first, with a preview.** `social.post` is held for the person's closed yes (within two minutes) whatever its
  AGENT.md line says; the preview is exactly what goes out. "Off" refuses it. Any other turn drops the hold.
- **Deeds.** She says "Sent" only when the site showed it sent; otherwise "I opened it … It isn't sent".
- **Crisis.** A turn the screening flags runs no tool (`held_for_care`), on the routes and on `/talk`.
- **No credentials anywhere.** Their passwords go to the sites in her browser's window; the cookies stay in
  `~/Library/Application Support/Amika/browser` on the Mac (owner-only), never in git, logs, CI or backups.
- **Private addresses.** `web.read` and the feeds fetch public addresses only: every redirect hop is checked, so a
  link can never reach her brain, Home Assistant or a router on the Mac's network (`bridge/eyes/fetch.py`).
- **Rare.** A site is read at most once a minute and 40 times a day, only on request (`browser.Pace`). No loops.
- **Logs** carry the tool's name, outcome and a count: never a query, a page, a link or a history entry.
- **Delete All** wipes her notes of what she found (`eyes_notes`, kept 7 days) and every held call. It never touches
  their browsers' own history or her browser's sign-ins (`python -m bridge.eyes logout` removes those).

## Setting it up (on the Mac)

    ./setup-mac.sh --web-search on   # SearXNG at a pinned commit, 127.0.0.1:8888, a login item (off: --web-search off)
    ./setup-mac.sh --browser on      # Playwright 1.66.0 and its Chromium in the Bridge's environment
    cd amika-watch-bridge && .venv/bin/python -m bridge.eyes login   # sign in to your sites once, then close it

`history.recent` needs Full Disk Access for Safari's file (System Settings, Privacy & Security, Full Disk Access:
the Bridge's Python); without it she says which permission and where. The country for the news comes from the
device's locale (the iPhone sends it with the call; on the Mac, the system's), used for that request only.

Bridge settings (`.env`): `SEARXNG=off` skips SearXNG (DuckDuckGo only); `SEARXNG_URL` (loopback only);
`AMIKA_BROWSER_PROFILE` moves her browser's profile.

## Tests

`amika-watch-bridge/tests/test_eyes.py`, with no live network: a fake search backend, saved made-up pages and feeds
(`tests/fixtures/eyes`), httpx's MockTransport, a made-up address book, a FakeBrowser, and made-up Safari and Chrome
history databases (`tests/eyes_fakes.py`); pages with planted orders; AGENT.md off for every tool in
`tests/test_agent_gate.py`. Not run on a real Mac yet (docs/KNOWN_ISSUES.md, Web-eyes).
