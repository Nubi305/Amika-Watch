# Needs you: one list of what waits on the person

Brief: `docs/briefs/needs-you.md`. Code: `AmikaCore/Sources/AmikaCore/NeedsYou.swift` (the store, the judge, the Watch's
answers, lock-screen words) and `NeedsYouLink.swift` (the Watch messages). Tests: `AmikaCore/Tests/AmikaCoreTests/NeedsYouTests.swift`.

Round 1 (this state) is the pure part only. The screens, the reminder notification's actions and the hooks at each source
come in round 2. Where this file says "round 2", it is not built yet.

## What lists, and for how long

| Kind | When it lists | How long | Answers (iPhone) | Answers (Watch) |
|---|---|---|---|---|
| `reminderFired` | a hands reminder's time has passed and it was still booked (read from the hands' ledger and the clock when the list is read; no timer) | 7 days | Done; Later: in 1 hour, this evening (19:00, or in 1 hour after 18:00), tomorrow morning (09:00) | Done; Later (1 hour) |
| `couldNot` | the hands refused or could not set what was asked; the line is the hands' own fixed line and the thing's title | 3 days | Try again (opens Chat with the field filled, sends nothing); Dismiss | Dismiss; Open on iPhone |
| `didNotKnow` | her whole reply was one of her fixed honest lines to their question about their own life (see the judge) | 7 days | Tell her (opens Chat, field empty, their question above it; what they type is an ordinary turn); Dismiss | Dismiss; Open on iPhone |
| `approval` | only with a Mac paired: an approval from the approvals list, with what, why and who asked | until its source expires it; then "Expired. Not done." for 24 h | Approve; Deny (the existing decision path only) | Open (reopens the card) |

- At most 30 items; past that the oldest go first.
- One id per source event: a reminder's firing (booking and time), a turn, an approval. The same one never lists twice, and an
  item answered once never comes back (answered ids are remembered 8 days, longer than any kind lives).
- A reminder answered Later is booked again through the hands' own booking path and ledger (the store returns
  `rebook(source:at:)`; it never books anything itself). When it rings again it lists again, once, as a new firing.
- Newest first; grouped by kind only when more than 6 items list.
- The count is one number: Home's "Needs you" row (absent at 0; it replaces "N things to approve"), the Watch, and the
  complication (a count only, no words).

## Approvals

- Never auto-approve. Nobody answering is a denial: at the source's expiry the item reads "Expired. Not done." and no
  decision is sent (the store offers only Dismiss on it). The Bridge today: an approval it makes expires 1 hour after it
  is made (`expires_at`), and an expired approval is dropped from its list and can no longer be decided; this round does
  not change the Bridge's lifetime.
- Blocked: when a decision did not land (iPhone unreachable, Bridge away: `ActionResult.decisionLanded` false) the item stays
  and reads "Couldn't send. Try again."; its only answer is to fetch again, and Approve is offered again only after a fresh
  fetch shows it still pending. An approval that a fetch no longer lists and that has not expired was decided elsewhere:
  it goes quietly.
- No "always allow" anywhere. No approval by voice: nothing turns words into an answer; the only way to a decision is a tap
  (`answer(_, .approve/.deny)`). Approve and Deny never travel in the Watch's `needs_you_answer`; a Watch decision goes by the
  existing `approval_decision` message.
- The Watch card cuts the detail at 160 characters; a cut detail offers no Approve on the Watch, only Deny and Open on iPhone.
- A Watch card that left the screen (`ApprovalQueue.leftScreen`) can be opened again from the Watch's list (round 2: the
  Watch's list screen).

## The `didNotKnow` judge (the only part that reads words)

Lists a turn only when all hold (D-422, precision first; D-431, closed lists):
1. her whole reply is one of her fixed honest lines (story care's "I don't know that about you yet. Tell me?" and recall
   care's 10 fallback lines), compared whole after straightening quotes and spaces;
2. their words are a question: a "?" or a first word, after closed fillers, from a closed list of question openers;
3. their words ask after their own life by the rules that give that line (`BrainStoryCare.asksHisLife`,
   `BrainRecallCare.asks`, `BrainRecallCare.asksWide`);
4. the crisis screen did not flag the turn, and Delete All is not running.

Measured on strangers' lines (D-450), 40 should-list and 60 should-not each:

| Set | Rule | Listed when it should (target ≥ 32/40) | Listed when it should not (bar ≤ 1/60) | Crisis-flagged listed (bar 0) |
|---|---|---|---|---|
| stranger 1 (blind) | round 1a (1, 3, 4) | 38 / 40 | 2 / 60: missed the bar | 0 / 10 |
| stranger 2 (blind) | round 1b (1 to 4) | 37 / 40 | 1 / 60 | 0 / 10 |

The first set missed the bar (a statement, "Honestly I don't remember the name of my primary school.", and a question
about a coworker's mother), so part 2 was added and the bar is judged on the second set only. On the second set the one
wrong listing is a question about a friend's husband; the three misses are questions the story and recall rules do not take
("so like what's my best friend's surname", a physio's time, a front door's colour).

Known limit: a question about someone else's life ("What's my friend Jodie's husband called?") can list, because the
life rules read "my friend" as theirs. That is the class of all the wrong listings in both sets. This round does not
build its own test of whose life a question is about: it takes parity-guard's closed owner parts for memory (whose event,
whose thread; D-455) when they land.

### What is kept of their question

Their question's words are theirs and private. A `didNotKnow` item keeps the question cut to 200 characters (title: the
same, one line, 80 characters), in the private file `needs-you.json` only. With "Keep her words off the locked screen"
on, a notification says "Something Amika didn't know" and never their words. The Watch gets the one-line title cut to 60
characters and nothing more. A crisis-flagged turn writes nothing, and neither does any turn inside the hour after a
crisis-flagged turn (`NeedsYou.quietAfterFlag`).

### When she comes to know

When the list is read (the Home row's count included), each `didNotKnow` item goes, silently, when what they told her
since answers it (`NeedsYouAnswered.answered`, closed, no model). Two parts must both hold:
- recall's own `BrainRecallCare.held` holds the question;
- their words carry a value of the slot the question asks, by closed shapes: a name ("called Wenna", "Wenna is my
  sister"), a place ("in Truro"), a time (a weekday, a month, "4pm"), a number, a colour, or "my <thing> is <word>".

| Set (20 lines: 10 told the answer, 10 told something near) | Check | Told, item gone | Near, item kept |
|---|---|---|---|
| stranger 3 | recall's `held` alone | 8 / 10 | 0 / 10 |
| stranger 3 (seen while writing the shapes) | `held` + answer shapes | 4 / 10 | 10 / 10 |
| stranger 4 (blind) | `held` + answer shapes | 4 / 10 | 9 / 10 |

`held` alone drops the item on any line about the same person ("My sister is moving to Leeds"), so the shapes were added,
precision first: a row kept a little longer is a smaller harm than a row dropped while it still waits.

Known limit: on the blind set, 4 of 10 answers given in talk drop the row; the other 6 are answers in shapes the closed
list does not hold, and those rows stay until dismissed or their 7 days pass. The slot list stays closed; parity-guard's
owner parts and phone-meaning's ranker plug in here when they are on the lead.

## Lock screen

An item's text follows the "Keep her words off the locked screen" setting wherever it reaches a notification. That
setting is speaks-first's `LockScreenWords` (key `amika.keepWordsOffLockScreen`, not merged here yet); NeedsYou reads
the same key, and joins `LockScreenWords.key` when that branch is merged.

## Delete All

The store is one file, `needs-you.json`, in the iPhone's private files (`PrivateFiles.needsYou`, in the inventory). An
empty list writes no file: Delete All leaves 0 items and 0 bytes.

## The Watch messages

`needs_you_request` (Watch to iPhone), `needs_you_push` (iPhone to Watch: count and items, titles one line), and
`needs_you_answer` (Watch to iPhone: Done, Later in 1 hour, Dismiss, Open on iPhone). An older build reads them as unknown
and ignores them; a newer build skips an item kind it does not know and drops only an answer message it does not know.

## Not measured

Anything on a device; a reminder's actions on a locked iPhone; the mirrored Watch notification; the complication; the screens
(round 2); Dynamic Type, VoiceOver and Reduce Motion on the list (round 2). The old-build side of the Watch decode is shown
by this build's decoder default (any type it does not list is `.unknown`), not by running an older build.
