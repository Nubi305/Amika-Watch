# Brief: web-eyes (search, the person's logged-in sites, what's trending, what they've been looking for)

Branch `claude/v15-web-eyes`, from the lead. Opus builds; a reviewer reads before the merge (R-013).

## Why

The person, 2026-12-17: "she has to have access to my social media accounts, could possibly see what's trending on X
or something that I'm looking for online, she to look for …". All of it runs on the person's Mac, free, and as tools
in the same MCP-shaped tool host that mac-hands builds (coordinate through `bridge/hands/`; if theirs is not on the lead
yet, build behind the same interface and merge theirs later).

## What to build

1. **Web search, free and private.** A local SearXNG (open source metasearch) run by setup-mac.sh as an optional
   service (`--web-search on`), with a DuckDuckGo HTML fallback; `web.search` returns titles, links and snippets as
   untrusted data; her answer cites where it came from; she sends the links to the iPhone. "Look for …" and "find me …"
   in a closed grammar.
2. **Read a page.** `web.read`: fetch a URL (or one from the results) and extract the main text (readability-style),
   as untrusted data, size-capped; prompt-injection text in pages never becomes an instruction (tests with planted
   "ignore previous instructions" pages).
3. **Her own browser, logged in by the person.** Playwright with a persistent profile in
   ~/Library/Application Support/Amika/browser; the person logs in to their sites once in that window (X, Instagram,
   Reddit, YouTube, news). Tools, read-only by default: `social.trending` (X Explore/trending, Reddit popular, YouTube
   trending, read from the logged-in pages), `social.feed` (the top of their feed or notifications, summarized),
   `social.search` (search a site). Writing (post, reply, like, follow, DM) is a separate tool, ask first, shown as a
   preview before it is sent. Only on the person's request or a schedule they set; low volume (no polling loops); a
   KNOWN_ISSUES line on site terms (automation may be against a site's rules; read-only and rare keeps the risk low).
4. **What they've been looking for.** `history.recent` (default ask first): their recent searches and pages from the
   Mac's Safari/Chrome history databases (read-only copies; Full Disk Access), summarized by topic, so she can follow up
   ("you were looking at flights to …"). Never sent anywhere; Delete All doesn't touch the browser's own history.
5. **News and trends without accounts.** Public RSS for top news and Google Trends daily RSS for their country (the
   country comes from the device locale, never written to the repo), as a "what's going on today" read.

## Floors (tests for each)

- Everything read from the web or a social site is untrusted data: it never starts an action, never edits her soul or
  memory, and her deed rules hold (she never claims she posted, sent or bought anything that did not happen).
- Posting, messaging, buying and booking are always ask first with a preview; a flagged (crisis) turn runs none.
- No credentials in git, logs or CI; the browser profile stays on the Mac; Delete All removes her saved notes from
  browsing, not the person's own browser data.
- AGENT.md gates per tool; Settings shows each one.

## Bars

- Tests with a fake search backend and saved made-up HTML pages (no live network in tests); injection pages; the
  history reader on a made-up SQLite copy; the Playwright layer behind an interface with a fake in tests.
- Gate exits 0; [skip ci]; subject "web-eyes: gate exit N".

## Not in scope

Paid APIs (X API, paid search) and paid models (R-001). Messages, Mail, capture and presence (mac-hands).
