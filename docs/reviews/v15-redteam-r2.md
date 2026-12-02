# Re-review: claude/v15-redteam (fixes d95d773..404d8fc, merge b65e761)

Independent reviewer (read-only worktree, probes), 2026-12-02. **Verdict: merge** (merged into the lead as f2789b2).

Tests at b65e761: Bridge 1134 passed / 8 skipped; bandit exit 0 (no B110); AmikaCore 545 in 81 suites; `swiftc -parse` on
all 23 changed Swift files. The iOS app on this branch had not finished compiling in CI (runs cancelled or queued): the
lead's run compiles it.

Earlier findings, all fixed: B1 (Swift 6 non-Sendable static CFString: now a computed property; no other stored CF or
non-Sendable static in the diff); N1 (checkpoint with busy 0: a GET during the finisher took 5 ms); N2 (finisher on
409/500, cancelled at shutdown, backups deleted off the loop); N3 (Face ID lock kept through Delete All); N4 ("Delete
anyway" sends force=true after a warning); N5 (ephemeral session, no URL cache, URLCache.shared cleared); N6 (Watch wipe
by message and queued transfer, handled id kept so a late copy can't wipe again); N7 (outboxes and uploads stopped before
the Bridge wipe); N8 (Watch look, streaming text and approval cards cleared); docs (RT-14 helper only, backup scripts per
D-29, stolen-key row in SECURITY.md); fill_every_store fills ideas, scheduled_tasks and alerts.

Non-blocking (sent to the red team as a follow-up): wipe_all's checkpoint still waits sqlite's 5 s on the event loop
(a GET took 4.73 s during DELETE with a reader held); a Watch Quick Idea arriving during the Bridge call can survive
(PhoneModel.swift:259-263); sendDeleteAll sends nothing before WCSession activation; an hourly clip already in flight is
kept by the Watch after the wipe; SparksModel (iPhone) and an in-progress Talk turn (Watch) stay in memory; no UI test
for the Delete All section.
