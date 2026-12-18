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
