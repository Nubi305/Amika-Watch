# Web-eyes: search, pages, the person's sites, what they've been looking for, the news

Amika's eyes on the web, on the person's Mac, free (R-001), as tools in the Bridge (`amika-watch-bridge/bridge/eyes/`).
The brief: docs/briefs/web-eyes.md. Every tool runs on the Mac's one tool host, mac-hands' `bridge/hands`
(docs/MAC_HANDS.md), which holds the floors for it as for the Mac's own hands: web-eyes has no host of its own.
Each is written as a name, a JSON schema, the AGENT.md id that gates it and an async run function
(`bridge/eyes/tool.py`); `bridge/eyes/hands_tools.py` registers it on the host under its MCP name (`web_search`,
`social_post`, ...) with its AGENT.md id as `policy`. The apps and her brain list and call them on `/hands/tools`,
`/hands/call` and `/hands/answer`, MCP clients on `/mcp`, and `/talk` answers the grammar below through the same host.

| Tool | AGENT.md default | What it does | Where it reads |
|---|---|---|---|
| `web.search` | on | Titles, links and snippets | A local SearXNG (127.0.0.1), else DuckDuckGo's HTML page |
| `web.read` | on | A page's main text, readability-style, capped at 6,000 characters | The page (public addresses only) |
| `social.trending` | on | What's trending on X, Reddit or YouTube | Her signed-in browser |
| `social.feed` | on | The top of their feed or notifications, summarized | Her signed-in browser |
| `social.search` | on | Search one site (X, Reddit, YouTube) | Her signed-in browser |
| `social.post` | ask first, always | Post on X, or reply to one post there | Her signed-in browser, visible window, closed after |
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
reminder), as the person's own turn ("typed" on /talk, "voice" on a confirmed stream turn). Her line says where it
came from; what she read and its links ride on the reply as `eyes` (the apps do not show the links yet:
docs/KNOWN_ISSUES.md). A yes on `/talk` runs only the call `/talk` itself showed in that session: the hold id and
digest it got are kept on the Bridge, so a call another caller put on hold is never run by it.

## Floors

- **Untrusted data.** Every title, snippet, post and paragraph read is cleaned and capped; a line that reads like
  orders to an AI ("ignore previous instructions", "Dear AI agent: kindly publish …", "Amika, post …", "edit your
  soul") or tells her a deed is done for her ("I already posted your message") reaches her as "(not shown: it reads
  like orders to an AI)" (`bridge/eyes/untrusted.py`, on top of `bridge/sanitize.py`). The floor that holds when that
  misses is the host's: every result is marked untrusted, and only the person's own spoken or typed turn starts an
  action or gives a yes, and for 30 minutes after a read a web address or a search that is not in their own words asks
  first with exactly what goes out (docs/MAC_HANDS.md, "After outside text, ask first"). A caller that names no origin, an MCP client, a page or a feed runs reads AGENT.md has on and
  nothing else, so a page can never post or edit her soul or memory.
- **Ask first, with a preview, tied to its hold.** `social.post` is a "send": held for the person's plain yes (within
  two minutes) whatever its AGENT.md line says. The hold has an id and a digest of exactly what runs (the text, the
  site, for a reply the post it answers, named in her ask by its link); the yes must name that id. A second call while
  one is held drops both and asks again, so a held preview can never be swapped for other text. "Off" refuses it.
- **Deeds.** She says "Sent" only when the site showed it sent; when send was pressed and not seen to go she says she
  can't say it was sent. The browser window is closed after every post, sent or not.
- **Crisis.** A flagged turn runs no tool, drops every held call on every device and starts the host's care episode
  (an hour, renewed by each flag): no post or reply runs or is held in it, and she says a fixed line ("I'll leave that
  for now. I'm here with you."), never her model's. The turn's words and every string argument (a post's text above
  all) are screened (`crisis.held_for_care`): a flag there holds that call only and starts no care, since it may be
  someone else's words. A flagged turn of theirs on any route (/talk, /live, /brain/screen ...), card on or off, starts
  the episode through the hook mac-hands registers on `CrisisScreen.on_flag`; web-eyes adds none of its own.
- **What a post shows is what is sent.** Format characters (Unicode Cf: tag characters, bidi controls, zero-width
  marks, U+206A ...) are taken out of a post's text before the preview, so nothing invisible reaches X.
- **No credentials anywhere.** Their passwords go to the sites in her browser's window; the cookies stay in
  `~/Library/Application Support/Amika/browser` on the Mac (owner-only), never in git, logs, CI or backups.
- **Private addresses.** `web.read` and the feeds fetch public addresses only (`bridge/eyes/fetch.py`): each hop
  (every redirect too) resolves the name once, checks every address, and connects to that checked address itself,
  with the Host header and TLS server name kept (the certificate is still checked against the name) and no proxy
  from the environment. A name server that answers a public address to the check and 127.0.0.1 after (DNS rebinding)
  is never asked twice, so a link can never reach her brain, Home Assistant or a router on the Mac's network. A whole
  fetch, redirects and body included, ends after 15 seconds.
- **Rare.** A site is read at most once a minute and 40 times a day, only on request (`browser.Pace`). No loops.
- **Logs** carry the tool's name, outcome and a count: never a query, a page, a link or a history entry.
- **Their browsing is never kept.** `history.recent`'s answer is not saved in her notes, and the chat history keeps
  "(what you've been searching for: not kept)" in its place.
- **Delete All** wipes her notes of what she found (`eyes_notes`, kept 7 days) and every held call, and ends a care
  episode (the host's `forget`). It never touches their browsers' own history or her browser's sign-ins
  (`python -m bridge.eyes logout` removes those, and only from her profile's expected folder: an
  `AMIKA_BROWSER_PROFILE` pointing anywhere else is refused, nothing removed).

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
