# release-gate: no build reaches the person until it is checked as they will see and use it

Opus builds (R-013). The user, 2026-12-22 (R-27807): "I need you to do a better job when you do a release or do an
update or make any new ability to actually make sure it's quality work." Why: build 51 shipped the floating window with
the wrong drawing (nobody looked at it on screen), and builds 47-51 shipped while crash-storm's product bar failed
setup, download and texting on the simulator. The gate and Compile check code; nothing checked the product.

## Steps (each gated, R-28900)

1. **The product bar on the lead.** crash-storm's harness (journeys: setup, download, texting, voice, watch, crisis,
   background, stop and new message, alive; seeds) lives on claude/v15-crash-storm and is not on the lead. Bring the
   harness and its workflow onto a branch that can merge (coordinate with crash-storm through the lead; reuse its
   code, don't fork it), runnable on ANY sha by workflow_dispatch, printing one `BAR journey=<name> result=pass|fail
   <numbers>` line per journey and a final `BAR-SUMMARY` line.
2. **Every surface, on screen.** A release-screens job that, for a given sha, captures every surface the person sees
   — Home, the floating window, the Watch face and its app, a widget, the Lock Screen Live Activity, the crisis card,
   setup's screens, the checkup, Settings > Amika's art — with the made-up test pack AND with no art imported, plus
   the look-source line (R-27806: never a drawn character), and prints them as base64 in the log like the other
   screenshot tests (decode with .github/scripts/screens_from_log.py).
3. **The release record.** docs/releases/<build>.md on the lead, written per release: sha, gate exit, Compile id, bar
   run id and per-journey results vs the last release, screens run id, the release-QA verdict (SHIP/HOLD, by a Fable
   reviewer who did not build it) and the note to the person (what's new, what was checked, what's known broken).
4. **The upload refuses without it.** testflight.yml's upload mode checks that docs/releases/ has a record for the
   exact sha being uploaded with verdict SHIP, a bar with no journey worse than the previous record and crisis pass,
   and a screens run id; otherwise it stops with a clear message. Tests for the checker (a record missing, HOLD, a
   worse journey, a different sha) that each fail it. The lead (me) writes the records; this step only enforces them.

## Bars

- The checker can't be skipped by the upload path; shown to bite on each refusal case.
- No secrets, certificate names or identifiers in logs (CI logs are public); no private art (made-up test pack only).
- R-024, R-97200, full gate, one Compile, and a dry run of the release check on the current lead (expected to HOLD
  today because the bar fails — that's the point).
