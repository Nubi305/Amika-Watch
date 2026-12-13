# needs-you: one list of what waits on the person

Branch `claude/v15-needs-you`. Opus builds; a Fable reviewer reads each round blind (R-013).
From `docs/COMPANION_NEXT.md` ("What we take", wave 2) and D-439: single ideas, never the thin-client shape. Everything
here must be useful on an iPhone and Watch with no Mac. The Mac's approvals join the same list when a Mac is paired.

## Why

Things that wait on the person are scattered or lost today (read in the code by the lead, 2026-12-12):

- A reminder that fired and was not acted on is dropped from the hands' ledger (`Hands.swift`, `HandsLedger.add` and
  `pending`). Nothing lists it afterwards. Its notification has no actions; a tap only opens the Amika tab.
- When she cannot do something or does not know something, nothing keeps it (`HandsOutcomes.refused` is memory only
  and read once; `BrainChoice.swift` says "nothing here keeps the request for later").
- Approvals (Mac path) live in memory on both devices. A Watch card leaves after 10 s and never comes back on the
  Watch: `JobsView` lists open approvals as titles with no way to answer. The Watch card cuts the detail at 160
  characters and still offers Approve. Nothing says what happens when nobody answers.
- Home shows "N things to approve" only; the Watch shows "N to approve" only.

## What to build

1. **`NeedsYou` in AmikaCore** (pure, Linux-tested): a closed enum of kinds (D-431), one small store, one count.
   - Kinds, version 1, and nothing else:
     - `reminderFired`: a hands reminder came due and was not acted on. Answers: Done; Later (closed choices: in 1 hour,
       this evening, tomorrow morning; each rebooks through the hands' own booking path and ledger, never a second path).
     - `couldNot`: the hands refused or could not set something the person asked for (closed set of the hands' refusal
       outcomes; the line shown is the hands' own fixed line plus the thing's title). Answers: Try again (opens Chat
       with the field filled, sends nothing); Dismiss.
     - `didNotKnow`: she gave the honest "I don't know that about you yet" line to a question about the person's own
       life. Shown as their question, cut to one line. Answers: Tell her (opens Chat with the field empty and the
       question above it; what they type is an ordinary turn, so the learn call and every care rule run as always);
       Dismiss. Never written for a turn the crisis screen flagged, never for a turn refused during Delete All.
     - `approval`: only with a Mac paired. The existing `Approval`, shown with what, why and who asked. Answers are the
       existing approve and deny, through the existing decision path only.
   - The store: a private file under the app's private files, injected directory and injected clock (F-ci-123: no
     test lets a fixed date meet `Date()`). At most 30 items, oldest out first. Lifetimes: `reminderFired` 7 days,
     `couldNot` 3 days, `didNotKnow` 7 days, `approval` until its source expires it, then shown as "Expired. Not done."
     for 24 h. One id per source event: the same reminder or turn never lists twice.
   - Delete All leaves 0 items and 0 bytes of the file, and the inventory test that lists every private file names it.
   - Lock-screen words: an item's text follows the existing `LockScreenWords` setting wherever it reaches a
     notification or a complication. The complication shows a count only.
2. **Approval card rules** (from the gap list, each a test):
   - Never auto-approve. Nobody answering is a denial: at the source's expiry the item reads "Expired. Not done." and
     no decision is sent. Write in `docs/NEEDS_YOU.md` what the Bridge does at 1 h today; do not change the Bridge's
     lifetime.
   - A Blocked state: when the decision did not land (iPhone unreachable, Bridge away) the item stays, reads
     "Couldn't send. Try again.", and Approve is offered again only after a fresh fetch shows it still pending.
   - No "always allow" anywhere. No approval by voice: no spoken word in Talk, wake or a stop phrase resolves an
     approval item (a test over the stop-phrase list and "yes / ok / do it / approve" in Talk: 0 decisions sent).
   - A detail that was cut (160 characters) offers no Approve on the Watch: it offers Deny and "Open on iPhone".
   - A Watch card that left the screen can be opened again from the Watch's list.
3. **iPhone**: one "Needs you" row on Home with the count (it replaces "N things to approve"; with 0 items the row
   is absent), and one list screen: items newest first, grouped by kind only when more than 6, each answerable in
   place. Dynamic Type through AX5, VoiceOver labels and actions, Reduce Motion. Reminder notifications get a
   category with Done and Later (1 hour) answerable from the lock screen; the answer goes through the same store call.
4. **Watch**: the same list (titles, one line each) with the answers that fit a wrist: `reminderFired` Done / Later,
   `approval` reopen the card, `couldNot` and `didNotKnow` Dismiss or "Open on iPhone". New message cases are
   additive (`needsYouRequest`, `needsYouPush`, `needsYouAnswer`): an older build on either side must ignore them
   without failing to decode the rest (test with a recorded old payload and a new one).
5. **Where items come from**: the smallest hook at each source, additive, named in your report: the hands' ledger at
   the moment an item's time passes with no action (not a timer of yours: computed from the ledger and the clock at
   read time, so nothing depends on the app being awake); the hands' refusal outcome; the turn's kind where the
   honest line was given (the turn door already marks it); the approvals list.
6. **`docs/NEEDS_YOU.md`**: what lists, for how long, what each answer does, what is not measured.

## The judge (D-450: measured on a stranger's lines before tuning)

- `didNotKnow` is the only part that reads free text. Before building its hook, have a stranger write 40 turns where
  her reply is the honest line to a life question and 60 where it is not (ordinary talk containing "I don't know",
  her honest line inside a longer true answer, a question about her, a crisis-flagged turn). Bars: listed when it
  should not be ≤ 1 of 60 and 0 for the crisis-flagged ones; listed when it should be: report it, target ≥ 32 of 40.
  If the first measurement misses, change the closed parts and report on a second stranger's set, never the first.
- Scripted days (unit, injected clock): 30 made-up days of reminders, refusals and approvals with answers at set
  times. Bars: the count on Home equals the store's count at every step (30 of 30); an item answered once never
  returns; a reminder answered Later appears in the hands' own list and fires again once; after Delete All 0 items
  and 0 bytes; after a relaunch mid-day the list is the same.
- The Watch decode test both ways. The no-voice-approval test. The cut-detail test.
- The lead's gate (`bash .github/scripts/check_all.sh`) green on your head, then ONE Compile, asked of the lead
  first, with at most two probe tests named in `docs/compile/REQUEST.md` (the list screen with one item of each
  kind; the Home row absent at 0).
- Not measured from here, say so: anything on a device, a reminder's actions on a locked iPhone, the mirrored
  Watch notification, the complication.

## Not yours

- memory-see's sheet and card (a learned fact's Keep / Forget is theirs; `learned` joins this list in a later round
  through your store's API, so keep the kind list easy to extend but do not add it now), `MemoryStore.swift`,
  `memory.py`, speaks-first's plan and ledger, `CrisisScreen*.swift`, `crisis_model.py`, the recall and deed care
  files (`recall_care.py`, `BrainCare.swift`, `BrainDeedCare.swift`): if you need a hook in one of these, stop and
  report the exact lines.
- The hands' grammar and its cancel rules (D-434). You may add the read of fired items to `HandsLedger` and a
  category to the reminder's notification; the hands' own tests and recorded sets must not change (0 verdicts differ).
- `PRIVACY.md`: draft the sentence for the new file in your report; the lead places it.

## Rules

- R-001 free models only: this feature asks no model anything. R-002: claim only what was checked; "not measured"
  for the rest. R-003: the gate passes before a push. R-004: push only to your branch, never force-push. R-005: do
  not change context-librarian. R-011: `[skip ci]` on intermediate pushes.
- D-337: "they" for the person in notes, comments and docs. D-422: precision first for anything that reads words.
  D-431: closed positive lists. D-188: no third-party SDKs. D-32 (this project's own): no real voice or personal
  text in tests; all test text is made up.
- F-ci-123: blocking test bodies inside `OffPool.run { }`, waits poll with `Task.sleep`, in-time decisions read an
  injected clock.
- Keep sub-agents to the stranger who writes the judge's set; give them no other set's text.
- Report to the lead (session_01E2Fzvjg9MPV57DYBrUApSA, by send_message) with the sha, the tables and the gate's
  counts at the end of each round.
