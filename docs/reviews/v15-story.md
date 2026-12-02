# Review: claude/v15-story

Independent reviewer (read-only worktree, tests re-run at the commit, probes), 2026-12-02. Branch: origin/claude/v15-story @ a187303

**Verdict: fix**

Tests: Re-run at a187303 in /tmp/rev2-story (worktree now removed). Bridge: 1014 passed, 1 skipped; the existing venv was enough, with no new dependencies (73 of those are in test_journal, test_postcard and test_contract). AmikaCore swift test: 515 tests in 77 suites passed, including 'Our Story journal'. swiftc -parse passes on JournalView.swift, JournalUITests.swift and PhoneViews.swift. CI run 46902844641 at a187303: bridge success, install-windows and install-lint success. The apple job failed in its iOS step: JournalUITests (seeded entry, light and dark screenshots, and the accessibility audit) passed, and the 5 failing UI tests are the base's 4 existing failures plus a ListeningUITests failure that looks flaky. wc-pair and install-macos were still queued. Probes, which I wrote and then deleted: Delete All during the write, the early-run freeze, the grounding bypass, stuck queued postcards, and the FEATURES order with the real v15-alerts scheduler.

## Blocking

### B1. amika-watch-bridge/bridge/journal.py

Delete All does not stop a nightly run that is already in progress, so the run writes the user's quoted words back afterwards. run_nightly reads the facts (the user's chat lines and idea texts) at line ~470, then awaits Ollama (timeout 120 s) at line 473, then calls store.save(entry) at line 486 without checking whether a wipe happened in between. bridge/messages.py already guards this exact case with a generation counter ("a Delete All during the refresh wins: nothing is put back"), but the journal has no such guard. The entry then queues a postcard too.

Failure scenario: At 21:05 the scheduler runs the journal and Ollama takes about 30 s. The user confirms Delete All at 21:05:10: chat_history, ideas and journal_entries are wiped. At 21:05:35 run_nightly saves the entry anyway. Probe: a writer that calls ctx.storage.wipe_all() inside write(). Result: 'rows after Delete All: 1, secret talk present: True', with chat_history at 0 rows. So 'my sister Zelda bakes plum cake' is stored again after Delete All and kept for 365 days. Fix: take a wipe generation before collecting the facts and drop the save (and the postcard queue) if it changed.

### B2. amika-watch-bridge/bridge/journal.py

An entry written before the evening locks that day, and the rest of the day goes into no entry at all. Cause 1: run_nightly returns the stored entry when one exists (lines 463-466), so the 21:05 run adds nothing. Cause 2: the next day's window (day_window, line 189) continues from the previous entry's covered_to only if that time is within 12 h before midnight; otherwise it starts at midnight. The iPhone's empty-state button 'Write today's page' calls POST /journal/run, so first use in the morning triggers this. The scheduler's run-now (POST /scheduled-tasks/{id}/run on v15-alerts) does the same.

Failure scenario: Probe: talk at 09:00, POST /journal/run at 10:00, talks at 15:00 and 20:00, scheduler run at 21:05, next night's run at 21:05. Result: the 21:05 run returns created=False with talks=1 and covered_to 10:00. Day 2 starts at 2026-12-02T00:00 with talks=0. Neither 'afternoon' nor 'evening' appears in any entry. Fix: a run before NIGHTLY_HOUR (or any on-demand run) should be replaced or extended by the nightly run, and the next window should always continue from the last covered_to.

### B3. amika-watch-bridge/bridge/journal.py

The check does not stop invented events, which brief must 4 requires and the module docstring claims ('so it cannot invent events', line 14). checked_sentences (lines 320-334) only checks four things: the sentence cites known fact ids, its digit numbers appear in the cited facts, it has no link, and it is short. Any invented event without digits passes. Numbers written as words ('five') are never checked, although docs/STORY.md says 'every number in it appears in a cited fact'. The model's title is not grounded at all; it only must have no digits and no link. The app then labels the entry 'Written on your PC from what happened today'.

Failure scenario: Probe: checked_sentences({'title': 'Your trip to Paris', 'sentences': [{'text': 'You flew to Paris and met your sister at the hospital.', 'facts': ['F1']}, {'text': 'You talked with Amika five times.', 'facts': ['F1']}]}, FACTS), where F1 is 'You talked with Amika 3 times in 1 conversation.'. Result: the title 'Your trip to Paris' and both sentences are kept. A real 7B model adding 'in the park' to 'Workouts: Running.' is equally accepted. The EchoWriter tests only pass because the fake copies the facts word for word. Fix: use default_title(day) or check the title; reject number words; require each sentence's content words to come from its cited facts (or keep the plain facts).


## Non-blocking

- bridge/postcard.py:158/183: a postcard can stay 'queued' forever. If ComfyUI forgets the job (its /history lives in memory and is cleared on restart), /history returns {} and the status never changes. Every GET /journal then makes one /history call per queued entry, one after another. Probe: 7 entries stayed queued, and 3 lists made 21 /history calls. Each call has a 10 s timeout and the iPhone's BridgeClient default timeout is also 10 s, so a COMFYUI_URL on a sleeping LAN PC makes the whole Journal fail to load. Suggest expiring queued postcards (for example after 6 h) and not polling inline in GET /journal.
- POST /journal/run waits for Ollama (120 s timeout) while the iPhone times out at 10 s. 'Write today's page' can therefore show 'Bridge offline - Check PC is on' while the Bridge is still writing the entry, for example on a cold model load. Not measured.
- There is no iPhone UI for the retention setting. JournalSettings.retentionChoices and BridgeClient.updateJournalSettings are never used in app code, so the user can change retention only with raw HTTP (must 3 says 'per the user's retention setting').
- The brief asked for 'a Journal tab'. The branch built a Home button plus a sheet instead; the reason (a sixth tab moves Settings into 'More') is documented in STORY.md, and accepting it is the lead's call. ef285a8 removed the only visible close control to pass the audit, so the sheet closes only by swipe or the VoiceOver escape gesture. Switch Control and Voice Control users get no button.
- journal.py:344: the plain fallback keeps at most 12 of up to 16 facts. On a busy day (6 talk lines and 5 ideas), the look, workout and digest facts drop out of the plain text; they still appear in counts.
- Retention: entries quote up to 6 of the user's chat lines and 5 idea texts per day for 365 days. That outlives the ideas' 30-day purge and chat_history's 500-line cap (spec 20.2). Workout types also stay in written entries after Health Context is turned off: forget_workouts deletes only journal_day_events, so STORY.md's 'Turning it off deletes the recorded workouts' is only partly true. Spec 20.2 says the Bridge keeps 'last value only, not history' for health data. The brief asked for workouts, so this is the lead's or user's decision.
- Delete All leaves the postcard PNGs in ComfyUI's output folder (amika_postcard_*.png; with the private workflow these may show Amika) and the jobs in ComfyUI's /history. STORY.md says that copy is 'the user's', which conflicts with the spirit of D-29 ('Delete All means all of it'). ComfyUI supports POST /history {delete:[id]}; files would need a documented step.
- journal.py:517: a BaseHTTPMiddleware on every request, only to count POST /look and /health-context. A hook in those two handlers or a pure ASGI middleware would be lighter. The full suite passes with it, so this is a design note, not a proven defect.
- UI copy: the empty state says 'Each night at 9pm Amika writes...', but the task runs at 21:05 and nothing runs at night until v15-alerts is merged and ordered before the journal. sourceLine says 'from what happened today' even for a late run about yesterday.
- Postcard PNGs (up to 8 MB each, 365 days) are stored as BLOBs in bridge.db, and the weekly backups copy them. DB and backup growth were not measured. refresh() also reads the whole /view body before the 8 MB check.
- COMFYUI_URL and COMFYUI_CHECKPOINT are missing from .env.example. postcard.register reads os.environ directly, so test_off_without_url... would fail on a machine whose shell has COMFYUI_URL set.
- CI run 46902844641 (a187303), apple job: both JournalUITests passed (the audit printed no Journal issues) and the screenshots look right; I viewed phone-journal-light. The iOS step still failed on the 4 failures already present on the base (Design dark audit, Look audit, Pairing scanner, Lab audit) plus ListeningUITests.testSwitchShowsConsentScreen ('consent screen did not appear'). That test is in Settings, which this diff does not touch, and it passed at 971e35f, so it looks flaky rather than caused by this branch.

## Claims not checked

- journal.py:14 'How an entry is made, so it cannot invent events': false (probe in blocking #3).
- docs/STORY.md 'every number in it appears in a cited fact': false for numbers written as words (probe).
- docs/STORY.md 'Turning it off deletes the recorded workouts': only the 2-day day events; workouts in written entries stay.
- docs/STORY.md / JournalView comment 'on iPhone a sixth tab moves Settings into More, which the five-tab UI and accessibility tests rely on': I did not check this.
- docs/STORY.md 'agreed with the alerts session': not checked as a message. I did check the API against origin/claude/v15-alerts:bridge/scheduler.py (BuiltinTask id/title/cron/deliver/run, register_builtin, run returning None gives 'nothing_to_send'), and it matches. A trial merge with the real scheduler wrote the entry.
- The committed ComfyUI workflow, render time and VRAM are marked 'not measured' in STORY.md: correctly flagged.
- JournalEntryCard/JournalHomeRow comment 'AmikaButton's glass style fails contrast on light (CI, 2026-12-02)': confirmed in CI run 46878478665 (AUDIT [Journal] Contrast failed, id='journalDone').

## Merge notes

- a187303 merges cleanly into the current origin/claude/epic-brown-wgr4lg (685f624); trial merge only, nothing committed.
- Against v15-alerts (trial merge): conflicts in amika-watch-bridge/bridge/features.py, tests/test_contract.py and AmikaCore/Sources/AmikaCore/BridgeClient.swift. All three are append-at-end conflicts, so keep both sides.
- FEATURES order matters and is silent if wrong: bridge.alerts and bridge.scheduler must come BEFORE bridge.journal and bridge.postcard, with bridge.hardening last. journal.register reads ctx.state['scheduler'] at registration time (journal.py:529). Probe with the journal placed first: the scheduler's builtins are only ['builtin-hourly', 'builtin-daily-summary'] and run('builtin-story-journal') gives ('unknown_task', None). In the right order the real scheduler gives ('nothing_to_send', None) and writes the entry. Alternative: move the registration into heart's ctx.state['after_features'] once v15-heart lands.
- After v15-alerts merges, tests/test_journal.py::test_no_scheduler_no_registration fails (it asserts 'scheduler' not in ctx.state). Reproduced in the trial merge: 1 failed, 74 passed. Delete it or invert it at merge.
- v15-bridge-ops' export.py has QUERIES['journal'] = 'SELECT * FROM journal', but the table is journal_entries, and SELECT * would include postcard_png (dumped through default=str as a huge bytes repr). At merge, change it to 'SELECT day, body, created_at, postcard_status FROM journal_entries ORDER BY day'. bridge-ops also touches features.py and .env.example (add COMFYUI_URL / COMFYUI_CHECKPOINT there).
- v15-bridge-ops' gpu_guard: the postcard's ComfyUI queue is not behind it. Consider this if ComfyUI shares the GPU with OpenAmika.
- v15-heart conflicts with the base in BridgeClient.swift, features.py and test_contract.py; the same append-at-end rule applies.
- D-46 (base 685f624, decision only so far): JournalUITests.testJournalAccessibilityAudit returns false for every issue. When the shared D-46 filter and largest-size check land, switch the Journal test to them and add the Journal screen to the largest-size check.
- Data lifecycle: the journal registers StoreSpec('journal', purge, wipe, count) and does not edit data_lifecycle.py. If the lead adds an in-flight or generation guard for Delete All, run_nightly needs it (blocking #1).
- AmikaPhone/Views/PhoneViews.swift: one line, JournalHomeRow(model:), after HelpersRow in HomeView. This may conflict with phone-wiring or design branches that edit HomeView.
- No entitlements, Info.plist keys, project.yml changes or migrations: the tables are new, created with CREATE TABLE IF NOT EXISTS. JournalUITests.swift is picked up by the existing AmikaPhoneUITests target (it ran in CI).
- postcard.PRIVATE_WORKFLOW is <repo>/art/private/postcard_workflow.json, resolved from bridge/postcard.py's location. If the installer branch moves the Bridge out of the repo layout, this path changes.
- memory/.records.jsonl auto-merged in the trial; I did not review it, as instructed.
