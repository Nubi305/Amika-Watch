---
title: Notes from branch claude/v15-phone-eyes
type: branch-notes
branch: claude/v15-phone-eyes
---
# Notes from branch `claude/v15-phone-eyes`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-3300 phone-eyes: her iPhone tools read only, iphone.now off by default, care episode 2 h from the newest flag
bridge/hands/iphone.py: PhoneEyes runs only 'iph read --app' and 'iph screenshot -o'; iphone_now (iphone.now, OFF default) keeps the front app name and bundle id in RAM for 2 min, no timer; iphone_look (iphone.look, ask first, confirm) deletes the screenshot before describing and wipes its bytes. Both take no arguments. Hands notes care_flagged_at on every flagged turn (call and answer); both tools refuse silently until 2 h after the newest flag or while care_checkin_open. Rejected: a background presence poller (iph read returns all screen text).
Why: The brief's floors (never act on the phone, no screen content, refused in care) and the lead's mac-hands review fixes (t

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-phone-eyes-3300 iphone-cli v0.1.17: no telemetry; only fetch is the pinned DDI; foreground app comes from a full accessibility read
Read from source at a614a2c7 (docs/reports/iphone-cli.md): only URL is raw.githubusercontent.com doronz88/DeveloperDiskImage at a pinned commit with SHA-256 per file (src/ddi.rs:22-32), fetched even when Xcode's copy exists; no HTTP client crate in Cargo.lock. Foreground app = first apps entry of an AX read (src/ax/tree.rs:379), which returns all on-screen text. Daemon socket 0600, no auth (src/ipc.rs:31-36). restart_accessibility defaults true and SIGKILLs axauditd (session.rs:505-527). Releases ad-hoc signed, not notarised; install.sh takes latest and strips quarantine. MCP tools limited with 'iph mcp --tools'.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-3301 phone-eyes: her two iPhone tools are read-only, off by default, and ask first
Decision: iphone_now is off by default and returns only the front app's name or that the phone is locked; it keeps the latest reading in memory for 2 minutes and runs only when called. iphone_look is ask-first, even when switched on; it takes one screenshot, deletes the file before the vision model describes it, and wipes the bytes afterwards. Neither takes arguments; only the code's two read commands can run. Both tools refuse until 2 hours after the newest flagged turn, or while the check-in is unanswered, whichever is later. Both outputs are marked untrusted.
Why: not stated in the transcript.

<!-- librarian {"since":"2026-12-18","evidence":["6c362383:L792 agent"],"by":["claude-code"]} -->

## D-3302 iph is installed only from the pinned tag, USB only, with the accessibility restart off (person decides first)
Decision: if the person approves iphone-cli, build the pinned tag v0.1.17 from source (commit a614a2c7d4a56486157457bfe466f3c6a76b7a64) with `cargo build --locked`, set restart_accessibility = false and idle_exit_secs = 300, use USB only, and install under ~/Amika-Private/iphone-cli with no sudo and no PATH change. Nothing is installed until the person decides.
Rejected: the project's install script, which takes the latest release.
Why: the vetting found a full-control tool with an unnotarised release that is cut on every merge and an accessibility restart on by default (docs/reports/iphone-cli.md).

<!-- librarian {"since":"2026-12-18","evidence":["6c362383:L792 agent","6c362383:L836 agent","6c362383:L846 tool"],"by":["claude-code"]} -->

## F-phone-eyes-3301 iphone-cli v0.1.17 risks found in vetting
iphone-cli (iph) v0.1.17 has full control of an unlocked phone (taps, typing, Home, Lock). Its local socket takes commands from any process running as the person. Release binaries are not notarised, a new release is cut on every merge, and the install script takes the latest one. By default it kills the phone's accessibility process when screen reads stall. The foreground-app read also returns all text on the screen. Build from source at the pinned tag and turn off the accessibility restart (docs/reports/iphone-cli.md).

<!-- librarian {"since":"2026-12-18","evidence":["6c362383:L792 agent"],"by":["claude-code"]} -->

## F-phone-eyes-3302 iph state and config directories can be overridden by env vars
iph's paths (src/paths.rs) read IPH_STATE_DIR (sockets, logs, operation record) and IPH_CONFIG_DIR (config.toml, personal scripts). The daemon spawned by iph inherits these, so tests point both at a temp folder. Diagnose lists both names.

<!-- librarian {"since":"2026-12-18","evidence":["6c362383:L823 tool","6c362383:L826 agent","6c362383:L831 tool"],"by":["claude-code"]} -->

## F-tests-3300 .github/scripts/checkall.sh step tools pytest (line 51) now also runs…
`.github/scripts/check_all.sh` step `tools pytest` (line 51) now also runs `tools/device/test_install_script.py`. The install script's header says 'no sudo', so its no-sudo and no-PATH checks read code lines only (the printed next steps and comments are excluded).

<!-- librarian {"since":"2026-12-18","evidence":["6c362383:L932 agent","6c362383:L938 tool","6c362383:L943 agent","6c362383:L951 agent"],"by":["claude-code"]} -->

## D-3303 Phone-eyes merge with the lead: the lead's hands host kept, phone-eyes changes reapplied on top
Decision: when merging the lead 4c259e679 into claude/v15-phone-eyes, take the lead's version of each of the 11 conflicted files, then add phone-eyes' changes back on top: iPhone ids in the four policy tables (agent_policy.py, AgentPolicy.swift, agent_gate DEFAULTS), `iphone.forget` in on_forget, `note_flag` as a hook with an optional time, `CareHeld`, and the route test.
Why: the lead's hands host had diverged (hold ids, taint, its care episode, on_flag hooks), and the conflicts were in the tool lists and host logic.
Rejected: keeping phone-eyes' host API, since the lead's already had a newer mac-hands and hands-more.

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1187 agent","6c362383:L1245 agent","6c362383:L1246 agent","6c362383:L1289 agent","6c362383:L1345 agent"],"by":["claude-code"]} -->

## D-3304 Device walk stops at once when iph is missing
Decision: when iph is not at the path given, the walk fails the first step and stops, with exit 3 and a pointer to tools/device/install_iphone_cli.sh.
Why: 'a missing iph should stop the walk, not fail every step.'

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1642 agent","6c362383:L1643 agent"],"by":["claude-code"]} -->

## D-3305 walk.sh runs Python without -I and drops the current folder from sys.path
Decision: tools/device/walk.sh runs python without -I and removes '' and '.' from sys.path.
Why: -I 'would also hide a user-installed Pillow'.
Rejected: -I.

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1483 agent","6c362383:L1484 agent"],"by":["claude-code"]} -->

## D-3306 Device walk report shows the run folder as ~/…, not the absolute home path
Decision: report.py shows the run folder relative to ~ (tilde()).
Why: 'The report shouldn't carry the Mac's home path, which can hold a name.'

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1597 agent","6c362383:L1598 agent"],"by":["claude-code"]} -->

## F-hands-3300 Lead's host taints a turn after untrusted reads; tests need one turn id per call
After the merge onto the lead's hands host, `test_hands_iphone.py` failed with `KeyError: 'iphone.now'` until the iPhone ids were back in agent_gate.DEFAULTS and the four policy tables. The host taints a turn that read untrusted data, so `iphone_now` followed by `iphone_look` in the same turn gave ['read'] instead of ['read', 'screenshot']; the fix was a separate turn id for each call (t1, t2, t3).

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1267 tool","6c362383:L1298 tool","6c362383:L1328 tool","6c362383:L1336 agent","6c362383:L1337 agent","6c362383:L1339 tool"],"by":["claude-code"]} -->

## F-merge-3300 Merging the lead refuses while memory/.records.jsonl has local changes
`git merge --no-edit origin/claude/epic-brown-wgr4lg` failed with `error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl`. Committing the file first ('Notes: records [skip ci]') let the merge run; it then conflicted in 11 files.

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1159 tool","6c362383:L1163 agent","6c362383:L1168 tool"],"by":["claude-code"]} -->

## F-phone-eyes-3303 iph reply, doctor checks, selectors and locked-phone signals
iph replies are {ok, outcome, error?: {code, message, hint}, elapsed_ms, ...} (unverified). `iph doctor` returns `ready`, `failing` (check names), `udid`, `connection` and `checks` with status ok/fail/warn/skipped/info. Its check names: developer_mode, developer_disk_image, pairing, connection, accessibility_tree, screen_unlocked, settings_in_front, touch_input, wifi, auto_lock, do_not_disturb. A locked phone shows as phone_locked: true (unverified) or the words 'unlock the phone', 'phone is locked' or 'device is locked'; a launch that fails on a lock returns code `launch_failed`. Selectors: label="..." (unverified), label~="..." (unverified), id=... (unverified), role=... (unverified), `index=N`, within=... (unverified), joined by spaces.
Source: iphone-cli at v0.1.17 (a614a2c7), src/doctor.rs, src/reply.rs, src/selector.rs, src/actions.rs.

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1411 tool","6c362383:L1417 agent","6c362383:L1424 agent","6c362383:L1433 agent","6c362383:L1438 agent","6c362383:L1439 tool","6c362383:L1530 tool"],"by":["claude-code"]} -->

## F-tools-3300 Write to an existing file fails until it has been Read
The Write tool refused an existing file with `<tool_use_error>File has not been read yet. Read it first before writing to it.</tool_use_error>` (tools/device/__main__.py). Read the file first (Read with a small limit is enough), then Write.

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1601 tool","6c362383:L1609 agent","6c362383:L1613 agent"],"by":["claude-code"]} -->

## F-phone-eyes-3304 The app has no 'Is she working?' page; the build number is only in Debug Info
No screen titled or worded 'Is she working?' exists in AmikaPhone. The only build number on the phone is Settings > About & Debug > Debug Info, row 'iPhone and Watch app', '<short> (<build>)', with no accessibility identifier. tools/device/walk.py reports the working page as 'not in this build' (neither pass nor fail) and reads the build there.
Why: Searched AmikaPhone's source for the device walk (2026-12-20)

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-3307 Device walk runs from a copy in ~/Amika-Private/device-walk, not from the repository on the Mac
Decision: the device walk is copied out of the repo (gh api repos/Nubi305/Amika-Watch/tarball/<sha> (unverified) extracted, then `tools/device/.` copied into `~/Amika-Private/device-walk/`), and `walk.sh --device-day` runs from that copy.
Why: The docs say it is one command and needs no copy of this repository on the Mac (docs/PHONE_EYES.md step 4, written in this session).

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1761 agent","6c362383:L1762 tool","6c362383:L1768 agent"],"by":["claude-code"]} -->

## D-3308 Device-walk screenshots are stored outside the repository; the store refuses a root inside it
Decision: walk screenshots go to one folder per run under `~/Amika-Private/device-walk/`, and `Store` raises ValueError when its root is the repository or inside it.
Why: The code's own error text: "screenshots stay out of the repository: choose a folder outside it" (tools/device/walk.py, L1783).

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1783 tool"],"by":["claude-code"]} -->

## F-phone-eyes-3305 Copying tools/device out of the repo without a clone works with gh api and tar
gh api repos/Nubi305/Amika-Watch/tarball/aad5f22 | tar -xzf - -C <tmp> (unverified), then cp -R <tmp>/*/tools/device/. (unverified) into a home's `Amika-Private/device-walk/`, produced all ten device files (walk.py, __main__.py, checks.py, driver.py, fake.py, install_iphone_cli.sh, report.py, tests) in a fake home (tested in scratch, not on the Mac).

<!-- librarian {"since":"2026-12-20","evidence":["6c362383:L1761 agent","6c362383:L1762 tool"],"by":["claude-code"]} -->
