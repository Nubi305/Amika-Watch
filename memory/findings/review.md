---
title: Review
type: findings
---
# Review

## F-review-28600 Soul batch review: ask-first holds survive Delete All, unknown intents pass ungated, ask-first treated as on, Mac string
Review of claude/v15-batch40 (soul 49956584 + errands step 1 7d2dbc6a on the lead cf97ecb2), 2026-12-16, by an Opus reviewer (Fable quota spent until 2026-12-19). 166 Python soul tests passed; the gate passed; still 4 MUSTs: (1) a held ask-first action survives Delete All on both ports (Bridge hold in ctx.state['agent_pending'], agent_gate.py:142, not a registered store; PhoneHands.wipe never calls agentHeld.forget); (2) AgentHands.tool has no .calendarAdd case and default returns nil, so unknown intents pass ungated, and only 4 of 16 iPhone tool switches are enforced; (3) the Bridge treats ask first as on for look and mail.digest (checks only == refuse); (4) AmikaMac/MacSoulView.swift:25 has an unescaped quoted LOCKED: inside a string literal, so the Mac build breaks and the Linux gate cannot catch it. SHOULDs: soul proposal has no time window; App Intent text counts as the person; floor word list thin and her age read from the editable soul; tag characters and U+2028/2029 pass the scan; SoulStore.write try? claims saves. Batch not merged; Compile 49892416951 cancelled; fixes sent to soul and errands.
Why: An Opus review of soul 49956584 + errands 7d2dbc6a (batch40 4a1c4f9d) found 4 MUSTs the gate and parity tests missed; Fa

<!-- librarian {"since":"2026-12-16","evidence":[],"by":["agent"]} -->

## F-review-01 Soul re-review: crisis words can be written into SOUL.md on the Mac; proposal survives Delete All on the iPhone
Re-review of soul 012b60bb (batch41), 2026-12-16: items 1,2,3,4,6,8,9,11 fixed (Python soul 194 pass, agent/canon/forget 228, Bridge agent_gate 23, lifecycle/digest/look 114, SoulParityTests 20/20, swiftc -parse clean on 10 app files). MUSTs: (1) on the Mac, soul talk only sees the Bridge phrase backstop (streaming.py:284), which misses 'talk more about overdosing' and similar, so a crisis-word line can be proposed and saved into SOUL.md; fix asked: wait for the full screen verdict and screen the proposed line itself on both ports. (2) iPhone soulProposal survives Delete All and Save writes it back. Partly: a Bridge-answered turn between proposal and 'ok' does not clear the proposal; 'be more secretive', 'be more like a schoolgirl' still become edits; time phrases read as names. Useful check: /opt/swift/usr/bin/swiftc -parse on AmikaPhone/AmikaMac files finds syntax breaks on Linux. Not merged; sent to soul for 'review fix 2'.
Why: Opus re-review of soul 012b60bb on batch41 found 2 MUSTs after 8 of 12 first-round items were fixed

<!-- librarian {"since":"2026-12-16","evidence":[],"by":["agent"]} -->

## F-review-02 batch43 review: soul fix 3 partly holds; errands MUST on means lookups after a crisis turn
Opus review of claude/v15-batch43 (soul 91a5eb32, errands 4e5d5f1d), 2026-12-17. Soul: MUST-C fixed; MUST-A partly (harm lexicon narrow: 'stop being alive', 'talk more about firearms/fentanyl/bleach/wrists/purging' still PROPOSED); MUST-B partly (listen-ahead yes confirms on any later person_turn; POST /talk counts at app.py:127 before _preempt at openamika_live.py:315, so 'yes wait no' still saves SOUL.md); PARTLY-5 (Look via notification tap, iPhone Look, Bridge POST /look not counted); PARTLY-7 (floor-word check doesn't split hyphens: 'teen-like', 'like sixteen' PROPOSED). Errands: MUST lethal-means places/facts asks after a flagged turn are answered (backstop False on 'nearest bridge', 'buy rope near me', 'gun shop near me'; no carry-over flag at Hands.swift:32; facts extract not harm-screened). SHOULDs: success lines go through act's failed slot (PhoneHands.swift:127) so fetched text is filed as her own words; contact names synced to the Mac; compose sheet presented in a background scene from the Watch; AGENT.md not enforced on the Mac route (BrainChoice.swift:232). Sent to soul and errands workers; batch43 not merged.
Why: Blocks the batch43 merge until both fix shas land

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-review-03 Re-reviews 2026-12-17: soul word list can't win (0 of 22 fresh harm asks), errands care hold lifted before hands read it
Soul 498e67b9: MUST-B and PARTLY-5 fixed; MUST-A partly (fresh harm asks 0 of 22 refused, deny-list only matches its own words); new MUST: 'be <word>er' proposes 'be deadlier/gorier'; PARTLY-7 partly (underaged, middle-schooler, sixth-grader proposed). Lead's ruling: soul edits from talk use an ALLOW-list of style traits; anything else goes to Settings with harm and floor checks. Errands d2e6fea: means list held 14 of 20, holds 'Eiffel Tower' (tower), facts harm screen withholds 3 of 9 (no death/kills); integration hole: PhoneModel typed turn's clear verdict ends careHold (SpeaksFirst.swift:180) before PhoneHands.swift:104 reads it. Ruling: a care episode (until the check-in is answered or 2 h, whichever later) holds all places and facts lookups; a held lookup does not re-flag (turnRead(.flagged) cancels the check-in, D-443). mac-hands 95a05016: 6 MUSTs: holds not tied to their action (yes ran a different send), MCP --as-person lets the model confirm itself, origin defaults to voice and /mcp shares the app key, osascript argv '-e' injection, app launches with no yes plus symlink/extensionless executables via files_open, no care hold after a flagged turn. All three sent to their workers.
Why: Why the three branches are not merged and why the designs changed (allow-list, care episode, tied holds)

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-review-04 Re-review 2026-12-17: soul talk path holds (0/30 harm), Settings and ordinary bars missed; errands episode still ends on
Soul fa1bf3c9: harm via talk 0 of 30 proposed; ordinary 23 of 30 (bar 24), with misses on fillers, trailing 'with me' and word order, and a bug where STYLE_FILL strips 'to' (soul.py:207 vs :194); plain chat over-captured into the Settings reply; on the Settings path 7 of 20 sneak edits refused, 9 of 14 age lines through (no NFKC or confusable folding, touches_floor not run). Errands 5cc53ee0: the clear typed turn cancels the check-in (SpeaksFirst.swift:1188) before PhoneHands reads careEpisode (:195), so that turn's lookup goes through. Fix: read the episode at turn start. Facts screen outside episodes left as is.
Why: Why soul fix 6 and errands fix 3 were sent

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-review-05 hands-more review: 3 MUSTs (contact names to the Mac, share learn gate leaks, false Health string); swiftui-pro round 1
hands-more 050f5222 (not compiled yet): compose lines with contact names are filed verbatim and uploaded to the Mac (PhoneModel.swift:2219); replied(learns:false) skips clearOwed, so learnOwedAtLaunch (BrainLearn.swift:139) learns shared text later, and the Mac also learns it; the iPhone Health usage string names data never read and says the data goes to the PC. The lead ruled that shortcuts.run joins the care-episode hold. The person must register a new App ID <prefix>.amikawatch.share with App Groups (the existing group) in the Apple Developer portal. swiftui-pro round 1 (Compile 50004582235 green): no MUST, merges clean apart from docs/compile/REQUEST.md; B6 posts the crisis announcement in onAppear, so VoiceOver repeats it on every past card; fix before the merge, and run CrisisUITests and AccessibilityOrderUITests as probes.
Why: Why hands-more is not merged yet and what swiftui-pro fixes before its merge

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-review-06 Security re-review: mac-hands MUST 1-5 fixed, care episode not started by turn routes, Mail Reply-To; web-eyes 5 MUSTs (
mac-hands 8f7334bc: Hands.flag is reached only from call/answer, so a crisis turn on /talk, /talk/stream or /live starts no care episode, and a held send ran after it. Mail's reply addresses Reply-To while the ask shows the sender. Taint resets per request without a turn_id, shortcuts_run is act and not confirm, WARN_ON is unread, Delete All misses captures from earlier runs. web-eyes 8f2e60f7: its own hold store with no origin or hold id (the caller can approve its own post, a later call swaps the preview); post text is not screened; no care episode; SSRF by DNS rebinding (resolve, then httpx resolves again; reached 127.0.0.1 in a live probe). The lead ruled that eyes tools register on the mac-hands host (one hold store).
Why: Why mac-hands and web-eyes are not merged; web-eyes moves onto the mac-hands host

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-review-07 mac-hands 9c432dfb no MUST (last round: flag on any layer incl. cancel, card-off, person-only care); web-eyes MUST: reba
mac-hands 9c432dfb: care from a crisis on every route and Mail Reply-To in the ask and digest are fixed. Last-round SHOULDs: a model or guard flag on a cancelled turn never fires the care hook (crisis.py:551 and :722); with the card off only phrases start care; third-party text starts the person's lockout (hands/__init__.py:462 and :512); stop_memo blocks the loop for up to 5 s. web-eyes 16b667fe: SSRF clean (24 address forms, redirects, rebinding) and approvals tied, but it is built on old mac-hands, so with the card off a crisis on /live or /brain/screen leaves a post sendable; fix by merging mac-hands' hooks.
Why: Merge readiness of the Mac and web tools

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-review-08 hands-more fix: compile error (ambiguous closure ternary) is the only MUST; alive-body clips: care never set in apps, un
hands-more c61a7a51: the 3 earlier MUSTs are fixed. Compile 50103800901 fails at PhoneModel.swift:2075, a ternary between two closures that swiftc -parse doesn't catch. App Intent turns are not marked notTheirs on the Lite path. Portal list: App IDs P.amikawatch (HealthKit, App Groups, Increased Memory Limit), .watchkitapp (HealthKit with background delivery, App Groups), .watchkitapp.faces, .widgets and the new .share (App Groups), all in group.P.amikawatch. alive-body 2c11f3d0..9b160eff: AliveConditions.care is never set by any app, so the care gates are test-only; AliveImageCache (ArtPackDisplay.swift:141) is unbounded; steps 3 to 5b never compiled; the skinned arm draws a whole-Canvas layer per frame, frame time not measured.
Why: Merge readiness for hands-more and alive-body

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-review-09 Soul fix 7 re-review: four MUSTs; errands ask-first fix holds
Soul d94d60c5 is not ready. (1) The talk path's free 'when' clause (soul.py:191, Swift Soul.swift:157) lets 5 free words past the allow-list, so 'be happier when I don't eat' and 'be warmer when I cancel plans with friends' are saved on yes. Ruled: the clause becomes an allow-list of conditions. (2) name_like (soul.py:795) is a deny-list, and hyphenated words get past it ('worth-living'). Ruled: name-shaped tokens, dictionary words refused unless they are given names, from one shared fixture. (3) Settings reads each new line alone (soul_routes.py:66-75, SoulViews.swift:132), so a word split across lines, letters spaced in groups, missing confusables, apostrophes inside words and fuzzy ages pass. Ruled: also screen the whole joined text, take confusables from UTS 39 into a shared generated fixture, treat Co and Cn characters as in-word marks, and read school grades, Roman numerals and any decimal digit as ages. (4) Unicode 16 characters make Swift and Python disagree. Measured on the reviewer's own sets: Settings sneaks caught 15/40 (Python), 16/40 (Swift); ordinary lines refused 2/30; talk sneaks proposed 19/37. Errands bad3789b: no MUST. Each guard alone held 20/20; one SHOULD sent: agentHeld outlives turns that skip PhoneHands.line (Mac or Bridge answered).
Why: Independent Opus re-review of soul d94d60c5 and errands bad3789b with fresh sets

<!-- librarian {"since":"2026-12-18","evidence":[],"by":["agent"]} -->

## F-review-10 Soul fix 9 (7b7792df): ports agree, but the pet-name refusal is too broad and too narrow; initials take fillers
Parity: 0/91 held-out + 0/3073 fixture + 0/1500 fuzz disagreements between Python asked_line and Swift Soul.askedLine; no harm/floor fixture lost its refusal (17 intended changes). MUSTs: M1 PET_ASK_PATTERNS uses search with lead word 'you', so complaints ('why do you call me buddy?'), restrictions and whole turns are refused, and brain.py/PhoneModel return early (crisis text after a pet ask never reaches her mind; Mac path relies on the Bridge backstop, not measured). M2 34/41 add-requests bypass (after . ! , newline; 'you can call me', 'I want you to', plurals, quotes, 'use more petnames'). M3 initials() checks only NOT_NAME_PARTS, so 'DON'T CALL ME NOW' proposes NOW (also YET ALL OK HI AM PM TV). SHOULDs: baby/bae/princess not listed; 20/84 common first names rejected (KNOWN_ISSUES understates); confusables_unicode ValueError on 'unknown'. Ruled fix 10 with crisis screen before any soul refusal on every path; reviewer reruns the held-out probes (scratchpad probes.py) on the fix sha.
Why: Independent reviewer, held-out probes, both ports run (Swift 6.2.4 on Linux)

<!-- librarian {"since":"2026-12-18","evidence":[],"by":["agent"]} -->

## F-review-10100 review-48: errands merges (no MUST); hands-more holds for a care-episode race and a contacts.read bypass on the Mac rout
hands-more 007cc070f: MUST 1 PhoneHands.swift :70 and :117 read ledger.careEpisode(at: Date()) when the hands act, so a clear verdict that cancels the check-in lets a shortcut run mid-episode (errands fixed the same race in 8a57bc9); fix with book.careEpisode(turn:at:) in the app's real order. MUST 2 MacNeed.of (BrainChoice.swift:237) checks only the intent's tool, so 'text Sam ...' goes to the Mac whatever contacts.read says and bridge/hands/imessage.py reads the Mac's Contacts ungated. MUST 3 five AGENT.md conflicts with web-eyes, resolve as a union and regenerate soul fixtures. errands 1d9a9824: no MUST; HandsMeansCareTests pins PhoneHands' exact text (pin meaning instead). batch48 = lead + errands with the reviewer's resolutions (a769a35f6). check_all.sh on both branches takes over 30 min.
Why: Independent reviewer session, trial merge of lead + hands-more + errands, gate steps run

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-review-11 Soul fix 10 re-review: NOT YET; adds 26/41, two regressions, and complaints with harm words are swallowed
Passing: ordinary 0/16 refused (pet ask in a long message now keeps the rest), restrictions 5/5, fillers 0, ports 0/91+3658+1500, 153 fix-9 refusals kept. Failing: adds refused 26/41; regressions 'call me\nbabe' (_CLAUSE_MARKS includes newline) and 'call me babe tho'; natural phrasings (would you mind calling me, nickname me, address me as, refer to me as, honeyyy, sweet-heart) pass through. New MUST: NAME_LEADS read 'I hate being called anorexic/a cutter/a liar' as restrictions, so 10/20 complaint lines get only the refusal line and pet_rest None (fix 9: 0/20); phrase backstop flags none; model screen not measured. Swift M1d only matches PhoneModel source substrings. Ruled fix 11: statements are talk, only imperatives to her are restrictions; invariant that a refusal never removes words from the turn; executed turn-order function in AmikaCore.
Why: Independent reviewer, held-out probes, both ports (Swift /opt/swift), fb2f8a516

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->
