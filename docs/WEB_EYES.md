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
  action or gives a yes. A caller that names no origin, an MCP client, a page or a feed runs reads AGENT.md has on and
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

## Web-act: her browser clicks, types and fills a form (registered; every site off until the person turns one on)

The brief: docs/briefs/web-act.md. Code: `bridge/eyes/act.py` (the layer and its tools), `act_browser.py` (her real
browser), `job.py` (a job of a few steps). The idea is microsoft/playwright-mcp's (Apache-2.0): the page is read as
its accessibility tree and acted on by role and name, never by coordinates, a screenshot or raw HTML. It is her own
thin layer over the Playwright she already uses: no Node server, no new dependency.

| Tool | AGENT.md id | What it does |
|---|---|---|
| `web_open` | `web.open`, ask first | Opens a site the person turned on, and looks at it |
| `web_look` | `web.look`, on | The page as a short list of what can be used: role, name, value, state; at most 40 things and 12 lines of its text |
| `web_check` | `web.look` | Reads the page again and says whether it shows the given words (the deed rule) |
| `web_find` | `web.look` | Reads the page's lines that fit one closed pattern (hours, phone, price, status, confirm, nothing, all, after a named thing): values for the scripted jobs (`docs/WEB_ACT_JOBS.md`), at most 12 lines, secrets masked |
| `web_click` | `web.step`, ask first | Follows a plain link on the site. A click on anything else is a press: the host hands it to `web_submit`, so it is asked about once, by its card |
| `web_type` | `web.step` | Types the person's own words into a field |
| `web_pick` | `web.step` | Picks one of a list's choices |
| `web_back` | `web.step` | Goes back a page |
| `web_submit` | `web.submit`, ask first always | A press, after the person's yes to its card (docs/WEB_ACT_CARD.md). No setting runs it without the card; off refuses it |

Floors (each with a test that fails when the floor is taken out: `tools/web_act_bites.py`, 33 of 33):

- **Ask first, always, for a mark.** `web_submit` is a "send" on the host: held for the person's plain yes whatever
  AGENT.md says, with the site, the button and every value she typed, picked or ticked. The hold's digest covers all
  of it; after the yes the page is read again and must still show exactly that. A page, a message, an MCP client or
  the turn that read the page cannot give the yes.
- **Under the yes, the network.** Her browser lets no request but a GET leave unless an approved press is running,
  so a box that saves when ticked, or a page's own script, sends nothing.
- **Page text is data.** Every name, value and line of a look is cleaned and screened; what reads like orders is
  not shown and cannot be a target; hidden elements are not in the list at all. The floors under that screen: no
  page can move her to another site (`web_open` runs only on a turn that has read nothing), and she types only
  words the person said (the request, or a later turn of theirs).
- **Never a secret.** A password, card, security-code, one-time-code or ID field is never typed into and its value
  never read; text that looks like a card or social-security number is never typed anywhere and never read back
  from the page. At a page with a password box she stops: the person signs in themselves
  (`python -m bridge.eyes login`).
- **Only sites the person turned on**, empty at first, at public addresses, http(s) only. Every navigation stays
  on the opened host; each hop of a redirect is checked; new tabs, downloads, WebSockets and service workers are
  closed; a page's own "are you sure?" box is dismissed.
- **Short jobs.** Eight steps a request (a yes does not restart the count), then she stops and says where she is.
  After a flagged turn nothing acts for the care episode and her page is closed. Delete All closes it too. A page
  nobody used for five minutes is closed.
- **The deed rule.** A job is "done" only when the page, read after the last act, showed it (`web_check` saw the words, or the job's own check passed; the runner decides when a job is over, `bridge/eyes/job.py`); else she
  says she can't say it worked.
- **Logs:** none. Neither module logs or prints; a page, a field's value and an address never reach a log.

On the Bridge the tools are registered on the one host (`bridge/eyes/routes.py`, `install_act`), behind AGENT.md:
`web.open`, `web.step` and `web.submit` ask first, `web.look` is on, and each id set to off is refused before the
tool is called (`tests/test_agent_gate.py`). The sites the person turned on are the lines of `WEB_SITES.txt` beside
AGENT.md (one host a line, `#` comments; `act.allowed_sites`): no file, no site.

**What is a press** (`act.leaves_mark`; 30 made-up controls in `tests/web_act_fakes.py` `CONTROLS`, on both
browsers). Only typing, picking, going back and following a plain link are steps. A plain link is an `<a href>` to
an http(s) address on the page's own host, with no click handler of its own, no inline handler on it or around
it, no `target`, no `download`, and a name that is not a deed's ("Delete", "Log out"). Everything else she can
click is a press: every button (`<button>`, `role=button`, an input of type submit, button or image), every box,
radio, switch, tab and menu item, a link with a handler, a link off the site. A `div` with a click handler and no
role is nothing she can name, so never a target. She never presses Enter: typing fills a field and sends nothing.
A press is asked about once, by its card: `Tool.becomes` on `web_click` hands the call to `web_submit` before
`web.step`'s own ask is raised. A look marks each press (`"press": true`).

The one change to the tool host: `Tool.after_untrusted` (docs/MAC_HANDS.md's rule "after an untrusted read a turn
runs nothing but reads" has this one exception, for the person's own turn, for the steps above; `web_open` does not
have it). Tests: `tests/test_web_act.py`, `tests/test_web_act_tasks.py`, with the made-up shop in
`tests/web_act_fakes.py`. What is open: docs/KNOWN_ISSUES.md, Web-act.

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
