# From talking to doing: repos that could give Amika abilities (the person's research, 2026-12-22)

Research only: nothing from it is installed. Repo numbers and licences are as the research read them on 2026-12-22;
check each licence again before taking anything (R-017: ideas, not code, unless the licence allows and the lead agrees).

## Where she already is

She already does a lot. Each ability is a switch in AGENT.md (on, ask first, off), with "Turn on everything" in Settings.
- **iPhone:**
  - reminders, alarms, timers;
  - calendar read and add, lists, weather, places, music, quick facts;
  - messages and calls through the system sheet;
  - Shortcuts, Health summaries, Contacts.
- **Mac** (`docs/MAC_HANDS.md`): messages, mail, apps, files, capture, web search and page reading. `web-eyes` adds her own logged-in browser (Playwright).
- **In progress:**
  - **smart-home:** Apple Home.
  - **phone-eyes:** iphone-cli for the real iPhone.
  - **tool-mind:** a small model to understand requests. Her word rules pick the right action about 57% of the time.

**So the gap isn't "no abilities".** It's three things:
1. **Acting on websites:** filling forms, clicking through steps, not just reading.
2. **Using any Mac app,** not only the ones with scripts.
3. **Understanding what you ask:** 57%. Your tool-mind brief is on it, and nothing newer beats its model list.

## The honest limit

Multi-step jobs ("find a table for Friday and book it") need a strong model to plan each click. Her free brain on your Intel Mac (gemma3:4b, about 8 s a reply on GitHub's Intel Mac runner, per your KNOWN_ISSUES) is fine for one-step actions, but slow and error-prone across ten steps. Three ways to handle that:
- keep her actions short and one-step;
- let a stronger model do the planning when you're willing to pay for one (**your call**);
- wait for a faster machine.

The tools below all work with any model.

## Ranked picks

### 1. microsoft/playwright-mcp · Apache-2.0 · 41.3k★ · pushed 2026-12-21 · NEW
- **What it does:** a ready MCP server that drives a browser through its **accessibility tree** (buttons and fields by name), not screenshots: click, type, fill forms, pick options, read the page.
- **Requirements:** Node.js 20+. **Runs on your Intel Mac.**
- **What it gives Amika:** her web-eyes browser can **act**, not just read. Examples: refill a prescription page you're logged in to, check a store's order status, fill a form you started.
- **Why this one:** it needs no vision model, so even a small model can name the right button. It also plugs into your MCP-shaped tool host (`bridge/hands/`).
- **Your rules still apply:**
  - every submit, purchase, send or post goes through ask-first and the Watch approval card;
  - page text stays untrusted data, which web-eyes already tests.
- **Not confirmed:** whether it can reuse web-eyes' persistent profile directly or needs its own.

### 2. openclaw/Peekaboo · MIT · 5.7k★ · pushed 2026-12-22 · NEW
- **What it does:** a Mac command-line tool and optional MCP server that **sees the screen and clicks and types in any app**, targeting buttons and fields by name ("Address and search bar" in Safari).
- **Requirements:** macOS 15 or later. Your Mac is on Sequoia 15.4 per INSTALL.md, so it qualifies. Intel isn't mentioned in the README, so **Intel support is not confirmed**.
- **What it gives Amika:** any Mac app becomes an ability, including ones with no AppleScript (a banking app's balance screen, a settings pane), without writing a script per app.
- **Catch:** it controls the whole desktop with your permissions. Its HTTP mode is off by default, stays on this Mac and needs a token. Keep it "ask first", and refuse it after a flagged turn, like mac-hands already does.

### 3. steipete/macos-automator-mcp · MIT · 884★ · pushed 2026-09-13 · NEW
- **What it does:** an MCP server with a library of **500+ ready AppleScript/JXA recipes** in 13 groups: system, files, browsers (Safari form filling), productivity, editors, creative apps, network, developer.
- **Requirements:** macOS and Node.js 24+. Works on Intel.
- **What it gives Amika:** a shelf of tested Mac actions for mac-hands to turn into tools. Per your R-017, take the recipes as ideas and rewrite them as her own tools; don't copy them in.

### 4. heznpc/AirMCP · MIT · 16★ · pushed 2026-12-21 · **earlier pick** (Dec 12 file), still not in your repo
- **What it does:** lets an agent use the Mac's Notes, Mail, Calendar, Reminders, Messages, Photos, Safari, Finder and Shortcuts, with a **check after each action** that it really happened.
- **What to take:** the "verified" step. It fits your deed rules (she never says done unless it's done). Small project, so ideas only.

### 5. openclaw/openclaw · MIT · 396.6k★ · pushed 2026-12-22 · ideas only (already noted in your COMPANION_IDEAS)
- **What it is:** the biggest open "AI that really does things": a local gateway with tools, skills, device nodes and 20+ chat channels.
- **Why not run it under Amika:**
  - It would be a second brain beside OpenAmika.
  - Its daily update check and anonymous telemetry are on by default (README).
  - Its skill marketplace is code from strangers; I didn't check its review process.
- **What to take:** how its skills are packaged and listed, as a model for how her abilities could be added one file at a time.

## Phone side
iPhone screen control is already in your `phone-eyes` brief (HyunSeob/iphone-cli, MIT, 240★, pushed 2026-12-17). Nothing newer is better:
- **leeguooooo/iphone-use** (590★) has no license;
- **jfarcand/mirroir-mcp** needs macOS 15 iPhone Mirroring and builds from source on Intel (Dec 12 file).

## Checked and skipped
- **browser-use/browser-use** (MIT, 124k★): now pitched around getting through bot checks ("stealth"). Not what you want her doing.
- **Skyvern-AI/skyvern:** AGPL-3.0.
- **browserbase/stagehand** (MIT, 26.4k★): good, but it calls a model on every step. Playwright MCP is lighter for your setup.
- **bytedance/UI-TARS-desktop** (Apache-2.0, 39.6k★): its vision model needs a GPU.
- **trycua/cua** (MIT, 36.8k★): Mac sandboxes for Apple silicon.
- **supermemoryai/apple-mcp** (MIT, 3.1k★): last push 2025-08-11. AirMCP and macos-automator are fresher.
- **Composio-style app connectors:** cloud accounts and keys, against your R-001.

## Recommended order
1. **Playwright MCP into web-eyes:** her browser can act, and every submit goes through ask-first.
2. **macos-automator recipes → more mac-hands tools:** fast wins.
3. **Peekaboo** for "use any Mac app", once a quick check confirms it runs on Intel.
4. **Keep tool-mind going:** understanding the request is still the bottleneck at 57%.

## Sources (read 2026-12-22)
**Repos:**
- https://github.com/microsoft/playwright-mcp (README)
- https://github.com/openclaw/Peekaboo (README)
- https://github.com/steipete/macos-automator-mcp (README, knowledge_base)
- https://github.com/heznpc/AirMCP
- https://github.com/openclaw/openclaw (README)
- https://github.com/HyunSeob/iphone-cli

**Your Amika-Watch repo:**
- docs/briefs/real-tasks.md
- docs/briefs/errands.md
- docs/briefs/hands-more.md
- docs/briefs/tool-mind.md
- docs/briefs/web-eyes.md
- docs/briefs/smart-home.md
- docs/MAC_HANDS.md
- docs/research/REPO_SWEEP_2026-12.md
- docs/research/COMPANION_IDEAS_2026-12.md
- AmikaCore/Sources/AmikaCore/HerAbilities.swift
