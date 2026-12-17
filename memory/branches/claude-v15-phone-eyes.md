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
