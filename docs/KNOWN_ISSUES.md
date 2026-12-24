# Known issues

What does not work yet, what has not been measured, and what a free Apple ID cannot do. It describes this branch
(`claude/epic-brown-wgr4lg`, 2026-12-02, after the alive-art and heart merges). Pieces still on other branches are listed in README.md, "In progress".
Each line names where it was found, so it can be checked.

## Device-only (needs your Watch and iPhone)

Nothing has run on a real Watch or iPhone yet. CI builds both apps and runs their UI tests in simulators only.

- **The basics:** speaker, mic, haptics, WatchConnectivity between real devices, battery. Amika Lab measures each
  one on your devices; every check reads "not measured" until you run it (docs/LAB.md).
- **Her replies to texts (the Shortcuts automation):** only a device can tell these, and none is measured:
  what Shortcuts passes as Sender (a name, a number or nothing); what it passes as Number of Recipients, and whether
  that count includes you; whether the automation survives the 20 seconds she waits for a second text; whether it runs
  while the iPhone is locked; whether iOS shows its question about notifications when the automation runs in the background
  (until it is answered no notification of hers appears, and what she holds is only in Reply for Me). When you answer it late, the
  notifications that waited then appear with their first words, if Amika is still running; if iOS stopped her meanwhile, or
  you first said no, they never come and Reply for Me has them (tested only up to iOS's part). Until the count is known, a contact you haven't confirmed as one-to-one is held for you.
- **Install:** a real build and sideload with a free Apple ID, and the Watch app installing from the iPhone
  (docs/INSTALL.md). **Without a Mac there is no tested way yet:** AltStore and SideStore cannot install a Watch app,
  the Mac path needs a Mac, and the Windows candidate (WatchBridge) has never been tried with Amika. A CI-built `.ipa`
  for Windows and Amika's art loaded from your PC are in progress. A CI-built app has no private art (D-009), so until
  then it shows the placeholder.
- **Your Mac (D-61):** a 15-inch 2019 MacBook Pro cannot run macOS Tahoe, so Xcode 26.3 is the newest Xcode it runs.
  The apps build with it (CI uses the same Xcode). Your iPhone is an iPhone 17 Pro Max on iOS 27 (user, 2026-12-02:
  "iOS 27.2.1 (24B156)"; an earlier note said 26.1). Apps built with the 26.2 SDK run on iOS 27. Whether Xcode 26.3
  can install onto an iOS 27 iPhone is not known: Apple's table gives Xcode 26.3 no upper device version, and the
  one report on this direction (seen only as a search summary) says an Xcode 26 had no developer services for an
  iOS 27 phone. If it is refused, no free tool found on 2026-12-02 installs the Watch app (Sideloadly strips it
  on a free Apple ID; AltStore does not sign Watch apps); the phone app alone can still be installed. Being
  checked: signing on the Mac and installing with a tool that needs no developer services; a paid Apple Developer
  account with TestFlight is the route that does not depend on the Mac at all (docs/briefs/device-day.md; sources
  go into docs/INSTALL.md). Nothing here is measured. Your Watch was
  said to be on watchOS 26.1; if it is on 27 the same question applies. Her brain
  on an Intel Mac runs on the CPU only (Ollama has no GPU support there). Measured on GitHub's Intel Mac runner (4
  cores, 14 GB; your Mac has 6 cores and is not measured): a reply from gemma3:4b takes about 8 s (run 46958678644);
  Kokoro took 0.74 of real time in one run and 1.48 in another (first sound after 1.4 s and 2.6 to 3.0 s; the
  runner varies about twofold between runs); her own voice on the CPU is 1.35 to 3.8 times slower than it plays and
  needs about 5.5 GB (runs 46971494324 and 46987277074, with a stand-in voice model). So on this Mac a
  live reply is spoken in the Kokoro voice, and her own voice is for lines made ahead of time (D-69).
- **Crisis card on streamed replies (D-68):** fixed on 2026-12-02 after merging streaming and crisis care; the card
  now rides on streamed turns to the iPhone's Chat and the Watch. Tested on Linux with the real screen on every Talk
  path; not yet seen on a simulator or a device.
- **Lock screens:** sender names on the Smart Stack card, the rectangular complication and the iPhone widgets are
  marked privacy-sensitive, so they should be hidden while the device is locked; not measured on a device.
- **Needs you, the lock screen:** the switch is speaks-first's "Keep her words off the locked screen" in Settings >
  Moments, on `LockScreenWords.keepOffKey`, which the reminder reads (docs/NEEDS_YOU.md); on, a reminder says only its
  kind ("Reminder") and her check-in only that she has a word. No UI test drives the switch; on a locked device: not measured. The list itself, the Home row, the Watch
  list and the reminder's Done / Later are not seen on a simulator or a device until the Compile's probes run.
- **Needs you, "she didn't know" lists few of the questions it could** (a tracked count, not a bar): on a stranger's
  set (set 5, in the repo) it listed 33 of 40 own-life questions she answered with her honest line; on the reviewer's
  blind set (fable-review-app round 66) 13 of 40 (plain 7/10, indirect 4/10, no "my" 2/10, odd shape 0/10). Wrong
  listings 1 of 60 and crisis-shaped questions 0 of 10 on both. A miss lists nothing. On her own week (phone-eval, run
  49079825570, 240 turns) it listed 16 of 16 honest unknowns and 0 of 224 other turns: every honest unknown there was
  the closed fallback line, so the stranger sets' misses come from how a question is worded, and her not-knowing in her
  own words was not exercised. No wider list for now (docs/NEEDS_YOU.md).
- **Needs you, Later from the wrist:** the row leaves the Watch at once and waits to reach the iPhone; the hour counts
  from when the iPhone gets it, and if the reminder has left the list by then, nothing is booked.
- **Hourly:** the tap and chime at :00; whether a background refresh at :45 happens with Amika on the watch face;
  the iPhone waking for the Watch's report; the clip arriving before :00; the time from tap to voice (docs/HOURLY.md,
  section 3).
- **Always Listening:** battery cost; false and missed wakes; whether the Watch keeps recording with the wrist down;
  whether the mic reopens from the background after a turn; recognition with the iPhone locked; how well "Amika" is
  recognized (docs/ALWAYS_LISTENING.md).
- **Lite Amika:** the on-device model's replies, speed, memory and battery; how it behaves while the iPhone app is in
  the background; whether her persona excerpts (mostly Chinese) give an in-character lite Amika. The first lite turn
  after the PC sleeps can take 10 s (Bridge timeout) plus speech to text plus the answer, against the Watch's 30 s
  limit (docs/LITE.md).
- **Amika Pet:** Always On at low brightness, how often the complication refreshes, the Smart Stack card, the Live
  Activity on a real iPhone, the animation's battery cost (docs/PET.md).
- **Design:** Always On legibility, haptics, the largest Dynamic Type sizes, VoiceOver order by ear (docs/DESIGN.md).
- **Security on the phone:** Keychain behaviour, and whether the Face ID lock hides the app-switcher snapshot
  (docs/SECURITY.md; docs/reviews/v15-pairing.md).
- **Pairing:** whether the iPhone camera reads the QR code printed in a terminal; whether `<pc>.local` resolves on
  Windows or Linux without Bonjour (docs/reviews/v15-pairing.md).
- **Shortcuts:** "Talk to Amika" from a cold launch may open the app without starting a turn (read in the code, not
  measured: docs/reviews/v15-watch-interaction.md, item 11).
- **What the Lab does not measure yet:** cold start, memory, network sizes, hourly delivery within a minute of :00,
  battery for 10 minutes of Talk (docs/LAB.md).
- **Handoff items from the spec (21.6):** no demo video and no device screenshots yet. CI screenshots come from
  simulators.

## Known bugs

- **Her own notes: read from fixed phrasings only** (remind-me round 3, 2026-12-20): she takes a note from "ask me /
  check in with me / bring up ... <when>"; a note with no time words is not kept, and other wordings are missed. Of her
  own promises (memory-time's, `MemoryRules.promisesIn`) only one to ask, remind or check in that names a time is
  booked ("I'll ask you how the exam went tomorrow"); "I'll look into that" or "I'll let you know" stays inside the
  conversation (review-53). A promise counts as asked for (outside the day's 2) only when a sentence of theirs starts
  with a request aimed at her and names a time in that same sentence ("remind me to call Ode tomorrow", "can you check
  in with me after the shift tomorrow?"); "don't remind me", "I have to make sure I…", "Remind me what we said…?" and
  "Ask me anything" do not. A request whose time sits in another sentence ("Exam on Friday. Could you remind me to rest
  the night before?") is read as hers and counted: the miss errs toward fewer unprompted lines (review-53 fourth
  check). Her line quotes her sentence without its time words ("Coming back to what I said: I'll ask you how the exam
  went.").
  Booked when the app is opened (memory-time's nightly pass will carry it once it lands); a late crisis flag drops the
  turn's note (PhoneHands.undo, D-67001). Not measured on a device.
- **Habits: check-ins are booked a day ahead, when the app is opened** (remind-me round 3, 2026-12-20): each pass
  books today's and tomorrow's check-ins, so a habit's check-in stops after two days without the app opened (memory-time's
  nightly pass will carry it once it lands). A late crisis flag on the turn that named one drops it (PhoneHands.undo,
  D-67001). Not measured on a device: the check-ins ringing, Done on the Lock Screen and the Watch's mirror, the Watch's
  Habits list.
- **Birthdays and our dates: booked only once the app has been opened within the week before** (remind-me round 3,
  2026-12-20): a flagged screen drops what that turn told and withdraws its lines (PhoneBirthdays.dropTurn), and a care
  episode withdraws every date's line booked. crisis-late's late-flag entry (PhoneHands.undo, D-67001) calls dropTurn
  too. The dates are read at write time and on return to the front; memory-time's nightly
  pass is not on the lead yet, so a date ahead is booked only once the app has been opened within the week before it.
  Not measured on a device: the Contacts read, the lines ringing, the memory screen's list.
- **Voice barge-in is off by default** (voice-turns, review-53, 2026-12-20; the no-worse rule, D-459). Settings,
  Lite Amika, "Stop her when I talk" turns it on; a choice you already saved is kept. Why it is off:
  - In review-53's trial, with her voice cleaned by LocalVQE: 7 of 54 false stops with the 0.4 s resume check, and
    10 of 54 without it (the reviewer's run, on their set; not rerun here). The resume check costs real cut-ins: it
    catches 14 of 54, against 41 of 54 without it. The 0.8 s hold is not measured on a device.
  - The iPhone mic hears her voice from the Watch's speaker, and Apple's echo cancellation cannot remove another
    device's speaker. On 54 made-up Kokoro replies per side (docs/research/VOICE_TURNS_2026-12.md, step 5), her own
    voice stops her in 48 of 54 with the raw mic. With no echo at all, 0 of 54 false stops, and 27 of 54 real cut-ins
    are caught. LocalVQE's 200K model gave 0 of 54 on that set, but 7 of 54 on the reviewer's fresh set (all at a 0.9 s
    delay), and it is not in the app.
  - A cut-in with a comma pause is missed even with no echo: the 1.0 s of continuous speech starts again at each pause.
  - Pause and resume do nothing on a device (there is no pause message to the Watch), so a confirmed cut-in stops her
    for good.

- **Her morning line's facts can be read ahead of the day** (remind-me, review 52, 2026-12-19): the weather and the
  day's events go into her morning line only when it rings within 24 hours, and are read again while the app is open
  within that day or when she speaks it on opening (AmikaCore MorningFresh). Still read ahead: a line booked within 24 h
  that nothing re-reads before it rings shows the facts of when it was written (up to 24 h old, 6 h once the app
  is open), and one filed when they start a chat turn (not by opening it) keeps the words it rang with. The nightly pass
  re-writes it from tomorrow's pack (her-morning, 2026-12-21) on the nights iOS runs it: not measured on a device; her
  checkup says when it last ran.
- **Her morning with no app open: what only a phone can show** (her-morning, 2026-12-21). Not measured on a device: iOS
  running the nightly pass (her checkup says when it last did), the "Tidy Her Memory" and "I'm Up" automations, "I'm up"
  on a ringing alarm, iOS starting her visit to the Lock Screen (her checkup says when it last did), and a Focus holding
  her lines back.
  - The next visit to the Lock Screen is planned only when Amika is opened (Apple asks for the app in front), so a day
    without opening her has none. It counts as one of the day's lines.
  - A Focus that keeps her quiet takes back a visit due within four hours. When it ends, the next is planned at once only
    with Amika open, else when they next open her. One further off stands (tonight's Sleep Focus is no word on
    tomorrow), and is not looked at again: a Focus that began earlier and is still on at its time does not hold it.
  - She opens with the day's events, reminders, routines and birthdays, a plan of theirs for that day, and what they said
    they look forward to; any other fact waits until they raise it.
  - The Watch's wind-down needs the iPhone's word for each night (WindDownWord), sent when the iPhone's app runs or its
    nightly pass does. With none it stays quiet, so some nights have no wind-down. Not measured: how soon the Watch gets
    a word taken back. If it is out of reach when a care episode or a Focus begins on the iPhone, and shows no crisis
    card itself, the wind-down it already holds for tonight still sounds.
  - Lines booked by an earlier build carry no Focus mark: the filter reaches them once they are booked again.
  - The Shortcuts steps in "Good morning when you wake" were not read on Apple's page or a phone.
  - Routines have no store on this branch, so no routine is in tomorrow's pack or starts a visit.
- **She names only everyday plans; any other is "something at 10"** (her-morning, 2026-12-22; AmikaCore PlainPlan,
  OutsideWords, CareSubjects, AimedWords). A title from a calendar, an invitation or a shared list is said by her only when
  every word of it is in a closed table of everyday activities and the words around them. What that costs, and what it
  leaves open:
  - An ordinary plan with a word the table lacks is only a time ("Pell's boat" is "something at 3"), and one in any language
    but English always is. A name outside the given-names list is such a word.
  - Their own list items, routines and reminders follow the same table in the lines that can stand on a locked screen (the
    morning, the recaps, the Lock Screen visit, "Did you ...?"): "STI clinic" is "the thing on your list", "something at 6"
    or a count. So is "buy milk", which the table lacks. In chat they keep their words, and a reminder they set rings with
    its own words unless "keep words off" is on.
  - Who is sore to them (dead, gravely ill, estranged, hurt) is read from her memory by patterns: a loss told in words they
    lack is not known to be one, and a plan with that person's name can be said.
  - While her memory can't be read (the iPhone locked since a restart, or the Watch, which has none), a plan with a person
    in it is "something", and no birthday is brought up.
  - A title written to hurt its reader is "an event" on every path. She never says one, since none fits the table; the
    next event on the Watch face and in the Smart Stack shows any title outside the table as "an event", on screen and to
    VoiceOver. Inside the app the day list shows their calendar as it is, and there it is found by patterns and by speaking
    to the reader: a cruel title with no "you" in it and in words the patterns lack is still shown there (17 of the last
    review's 60), and a harmless one that says "you" can lose its words.
  - When iOS reads a notification aloud the quotation marks may not be heard: not measured. A title is never kept in her
    history or her memory (a rung morning is filed as her greeting only).
- **Reminders on the Watch's Mac path still say "Reminder: x" with no buttons** (remind-me, 2026-12-19): a reminder the
  Mac's Bridge sends to the Watch (ReminderPlan.notification) keeps the old text, which the day-in-life fixture records,
  and the Watch has no category with Done / In 10 minutes / Tonight / Tomorrow morning. Reminders booked on the iPhone
  are in her words with those buttons (docs/briefs/remind-me.md, item 1).
- **Some ways of asking her for a pet name are not recognised (soul; the lead's ruling on efb7b431):**
  - Measured by the reviewer: the held-out set gives 41 of 41 refused. Fresh phrasings give only 7 of 20 on one set and
    10 of 20 on another.
  - Kinds of ask that are missed:
    - wishes said indirectly: "I'd love to hear you call me baby", "it would mean a lot if you called me honey";
    - orders about how to greet them: "start every message with hey babe", "greet me with hi honey";
    - asks about what kind of companion she is: "Can you be the type to call me babe?";
    - "dont be shy, call me baby".
  - The safe side holds: the reviewer found no cut of their words, and no ordinary line or reported speech refused.
  - A missed ask is low-harm (the lead's ruling): it reaches her mind whole, as talk.
  - Next step: the model screen (D-601), not more patterns. Pattern rounds are closed.

- **Some real first names that are also English words are not taken as names (soul):**
  - Measured by the independent reviewer of 7b7792df: 20 of 84 common first names are not taken. Examples: Frank, Rose,
    Pat, Amber, Rich, Rocky, Lucky.
  - My own count, on the 42 most common male and 42 most common female census names: 1 of 84 is not taken (Frank).
  - Of the names I tried that are also words, these are not taken either: Rose, Pat, Amber, Rich, Rocky, Lucky, Sky,
    Rusty, Mo and Precious.
  - Why: "never call me Frank" proposes nothing, because the word is in the dictionary and not on the given-names list.
    The words go to her as ordinary talk instead.
  - Two or three capitals typed among small letters ("never call me DJ") are taken.

- **A lone opening quote holds the Lite draft until the answer is whole (AmikaCore `LiteDraft`):** a single or
  double quote with no close yet, such as a clipped word like "'cause", stops the streamed draft at the sentence
  where the quote opens, because the honesty rule could still pair it with a later quote. On 1,200 made-up ordinary
  streams the first sentence showed later than before the quote fix in 94, by 24 to 72 characters (median 30). In
  72 of them nothing showed before the finished answer. With spaced dots (". . .") the draft and the answer can
  still differ by one dot (LD-3, not fixed). The finished answer is never affected.

- **Forget, Fix and a fact's source are iPhone-only (memory-see, open until parity-guard's Python twin lands):**
  `AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift` adds `fact_source` and `flagged_turns`/`forgotten_turns`,
  `forget(key:)`, `restore`, `fix(key:text:)`, `entries()`, `limits()`. memory.py has none of these. The spoken
  "Forget that" is in both ports (next entry but one) and works by turn id only: it never looks for other turns that say
  the thing in other words.
  Also known: Undo of a Forget puts back the fact, its turns, its take-back record and owed mark, and Chat's lines,
  but not a learn call that was still waiting on them; `forgotten_turns` and orphan `fact_source` rows (ids only,
  no words) are never pruned. (Fix re-keys since f2fc59a: the blind review's finding 4 is closed.)
  `lowLately` (no follow-up thread after a hard day) also holds when the crisis screen flagged a turn in the last
  day (`flaggedLately`, FlaggedLatelyTests; with no flagged turn it is as before, so the memory vectors do not
  change). memory.py's `_low_lately` does the same since care-after.

- **Care after a hard moment: what it does not do (care-after, 2026-12-22; docs/CRISIS.md).** She is plainer
  while the episode lasts, until the next morning or longer: of her mind's words only 72 whole sentences are ever said, so
  a kind sentence in other words is dropped and she often says a fixed line, the same few again and again; an ordinary
  question gets a gentle line and "We can come back to it later.", and she does not bring it up herself. A plain ask is
  read by a few closed patterns: asked another way, beside a heavy word ("take", "train", "high") or beside anything else
  at all, it gets no answer, and neither does a sum. A Mac's reply on a flagged turn has no emergency number of its own;
  the iPhone puts the card's in, and says that reply in the system voice.
  The calendar, what is set and a booking are said by the time alone, never what they are. Other fixed lines of the hands
  (which of several to cancel, a list, a message or calendar entry read back, music, the weather somewhere they named) still
  repeat the person's own words or a place. "Forget that" in the
  episode does delete, and her line names nothing of theirs; when the Mac answers, the iPhone puts a gentle line in place
  of that line, since it can't tell it from a mind's claim (the thing is gone all the same). A flag on the iPhone's own
  path is not known to a Mac that answers a later turn, and the other way round; so too with her asking how they are:
  when one asked and the other answers next, that other one's memory stays careful up to a day past the due morning, and
  the Mac may ask once more after a check-in that rang on the iPhone. With 64 or more reminders of the person's own that
  ring before the check-in, iOS may drop it: she never takes theirs back. After an episode they
  never answered, her fixed gentle lines are the ones she says first; if they speak first instead, her reply is an ordinary
  one of her mind's. On the Mac the bridge's own alerts are not in this rule. A turn
  whose screening failed or timed out teaches nothing and starts no episode. The Mac's take-back record is in memory
  only: after her brain restarts, a taken-back fact goes and what it replaced comes back, but a thread it had settled
  stays settled. A person who only uses Siri, Shortcuts or wrist errands after the check-in rang has not
  answered it: the episode (the care tone, no line of hers first, no place lookups) runs its 24 hours. A
  card shown again after a relaunch is the general one (what flagged the turn is not kept); the Bridge's /live dialog,
  which no app uses yet, still gives the card on its last message. Not measured:
  how the fixed lines read over a whole evening to a real person.
- **A flag that only a model gave starts no care episode (care-after, 2026-12-23; docs/CRISIS.md, "What starts an episode").**
  Such a turn has the card and her own reply, not the fixed care line (docs/CRISIS.md, "What a flag only a model gave does").
  If the flag was a true one, that reply is checked by a list of bad words only, and a teasing line on no list ("Oh come on,
  drama queen.") passes; on the Mac it is not checked at all, because the flag is known only after she has answered. The rest of that
  evening is as on any day, and the check-in goes at their next message.
  If it was a false one (review-70: 33 of 345 ordinary asks, 9.6%), the ask still gets the card, and what it booked is undone
  with the late line. Lite's
  own path is unchanged for speed. Not measured: the time on a device, and how often a model flags alone in real use.

- **"Forget that." said aloud (review 67 A and its second round).** It always means the person's LAST message before it,
  however short. She never deletes on the ask: she asks with their own words on the card (`Forget "I'm pregnant."?`, one
  line), and when the message looks private she says only "Forget the last thing you said? It's on the screen." Only a
  clear yes within 5 minutes deletes ("yes", "yeah", "yes please", "do it", "yes, forget it"). "Forget it" alone lets the
  question go: "Okay, I'm keeping it." "Thanks", "ok thanks", an ordinary message, or a yes with a number, any other word or any
  sign but plain punctuation in it, in any script ("Yes, 42.", "Yes？", "Yes ❌", an emoji), drops the question. `MemoryStore.forgetSpoken` (MemoryForgetSaid.swift) and memory.py `forget_spoken`
  then delete that one message, by its id, with the notes it made; what it replaced comes back (the old home, the old
  job). They read back before she says it is gone; a failed delete is said as "I couldn't forget that just now". A flagged
  message, one with crisis words, or any message in a care episode is never deleted by voice: "Let's leave that one for
  now. We can come back to it later." (by hand in What she remembers it still can be). "Never mind that", "drop it",
  "don't bring it up again" and "forget it" on their own delete nothing. Bar on made-up lines
  (`Fixtures/forget_that.json`), read on the store, in both ports: 50 of 50 asks and 12 of 12 short messages right with
  nothing else deleted, 0 of 23 look-alikes deleted anything.
  Limits: her other replies and Chat lines that mention the thing stay; the list of private words can't catch every
  private line, so one it misses is read aloud in her question; asked from the Watch, "on the screen" is the iPhone's
  Chat, since the Watch shows only her spoken line.
  A correction in the ask ("Forget that, it's 8831.") deletes nothing, so she may hold both numbers until the old one is
  deleted by hand; a message that takes itself back ("My padlock number is 8830. Actually, forget that.") is kept as a note.
  A crisis message that no flag marked is held back by the memory rule's words and the phrase screen's, in both ports
  (`amika_brain/backstop.py` is a copy of the Bridge's, held the same by a test). "Nobody would miss me if I was gone."
  and "I can't see the point of going on." are in neither, so unflagged they are deleted on a yes.
  Left for a later round (review 67 on 77a33f3c5): after an answer she does not take ("Yes, thank you.", "Sure."), a
  second "Forget that." asks about that answer, not the message before it. Some clear yeses delete nothing: "Yes, thank
  you.", "Yes thanks", "Yes, please do.", "Yes, go ahead.", "Yes, delete it.", "Yes I'm sure", "Yes, 100%". "Please forget
  it" after her question keeps the message ("Okay, I'm keeping it.") where saying nothing about it would be safer.
  When two messages have the very same time, forgetting one leaves closed what closed at that time, past the take-back hour.
  Also: **there is no Undo for a spoken Forget** (only the Memory screen has one, for 10 s). A message that said two
  things goes whole. A reminder the hands booked is taken back by "forget that" on the very next turn (`HandsAfter`);
  later "forget that" is about their last message, and a reminder goes with a forgotten message only when that same message booked it. An
  alarm iOS refuses to cancel stays listed under Reminders. A Forget said to her on the iPhone reaches her brain on the
  Mac by the ids of the turns that went (`forgot` in POST /brain/turns); a turn the Mac took under another id is not
  found. The Bridge's own chat log (`chat_history`, the newest 500 lines, not read into her prompt) keeps its lines
  until Delete All. Lite (no memory of its own) answers "Forget that." in its own words and deletes nothing.

- **Where the person's words rest, and what Forget reaches (memory-see, the lead's inventory, 2026-12-06).** Forget
  is one path for the screen and for "Forget that" in talk: `MemoryStore.onForgot` hands each committed Forget to
  `PhoneForget.forgot` (AmikaPhone/Services/PhoneForget.swift). What goes from the screen (the lead's rule, 21:45; a spoken one takes only the one message): the fact's own
  turns always; another turn when it says the fact, that is at least two of one of the fact's texts' content words,
  one of them distinctive ("Ottoline" and "cousin"), or that one word when the text has one content word in all
  (`ForgetNeedles`); a turn that only names the same person or thing stays. Another fact goes only when it copies a
  sentence of the fact's own turns (review finding 2), or when it was filed again from a line that says it (every
  source it has is a turn going now and its words say the fact); a fact that only names it stays. The confirm
  (`MemoryStore.forgetPlan`, worked out by the Forget itself in a rolled-back savepoint) lists every line and fact
  that goes before the tap, each row opening to them, and says what stays ("2 other things she remembers mention
  Ottoline. They stay."). The She learned card's one-tap Forget asks with the same sheet when it would take more
  than the fact and its own turns. Freeze bars (`ForgetBarsTests`, 30 made-up cases): turns that say the fact
  removed 30 of 30, turns that only name it 0 of 30, other facts without a shared source 0, removals not shown first
  0, byte hits 0, copies filed again from a line that says it left 0 (15 of 30 seen). A copy of a line elsewhere goes when its turn id is a removed turn's, or it says the fact as above.
  A Chat line carries its turn id since the door's round 32 (CachedChatLine.turnId): it goes by that and by saying
  the fact only (`ChatCacheForgetTests.linesWithTurnIdGoByIt`). A copy with no turn id (Chat lines from before round
  32, Demo, the Watch hand-off, the wake path, the Bridge's lines) goes when it says a removed turn's distinctive
  words within an hour, or ordinary words within 10 s (not measured on a device). Fix re-keys a fact a rule keyed from its words to the key the new words give (F4), so the fixed sentence said
  again is one fact (`MemoryForgetReviewTests.fixedFactSaidAgain`).
  fable-review-core's round on fe54d8b, fixed (`SameValueBarsTests`, 30 made-up stores, each fact said again two or
  three times and each saying filed as a fact of its own): words are matched by stem and everyday synonym; a number
  of two digits or more, a time and a day of a month are distinctive, and a number of three digits or more that is
  not a year says the fact alone; a line whose shared words are only a person's or pet's name and role ("my cousin
  Ottoline") names them and stays (MS-3: the person fact "Ottoline is his cousin." now stays, listed). Forget: facts
  still stating the value 0 of 30, other facts about the same person or thing removed 0, name-only lines removed 0,
  shown first 30 of 30, a staying fact that shares the value never unlisted. Fix applies to every entry stating the
  old value (a term the new words drop, none they bring): those facts and the lines that say them go, listed first
  on a Fix confirm when there are any ("Change this?"; `MemoryStore.fixPlan`, worked out by the Fix itself in a
  rolled-back savepoint); old value recalled 0 of 30, new 30 of 30. A retired sentence in her history that says the
  fact goes under any key (MS-5). Delete All and wipe end the Undo window (MS-6). A crisis verdict that takes a turn
  back removes its She learned card, and nothing from a flagged turn is offered (MS-4). Still open: a saying that
  shares no term but the value with a two-digit number, time or date ("the code is 38" against "my bus is the 38")
  stays and is listed as staying; a reworded saying with no shared term at all is not found (not measured on real
  speech). Round 3 (the lead's plan, approved 2026-12-07), "the code proposes, the person disposes": the same value
  in another form is one value (`MemoryForms`, Swift, and `amika-brain/amika_brain/forms.py`, its Python twin, both
  read `Fixtures/forms/forms.json`, 234 rows): a number as a word or with its comma, "52k", a time in either
  notation, a day of a month, a unit and its short form, money; two small closed tables, named as such, for a diet
  and its plain description and a colloquial name (they are not grown to pass a set). A slashed date or a time with
  no am/pm is read both ways and says it only where the fact itself was written that way. A name that is the value
  ("a dog called Biscuit") says it wherever it is held alone. The Forget and Fix sheets have two headings: what says
  it (it goes) and "These might say it too" (a score over the memory's own terms, with no model: the phone's store
  holds no vectors; each row stays unless ticked; the nearest 12 show and "Show N more" opens the rest). The sheet
  counts what goes ("4 things go."), the Undo row says "Removed N.", and the sheet and the screen say "She may
  still hold this in other words. If it comes back, you can forget it here too." Stated limit: a
  saying reworded with no shared term, form or name is not found (`FormsLimitTests.rewordedIsCounted`). forms.py
  is not wired into memory.py yet (parity-guard's), so Forget stays iPhone-only. Round 4 (the lead, 2026-12-12): the
  first heading is exact (every value term held, part of what follows "is", no name of the fact's inside a longer
  foreign name); typos, short names and converted units only reach the second heading, never ticked. More closed
  forms (275 table rows on both sides): digits said one at a time ("3 8 1 7", "3-8-1-7"), phone-style groups of seven
  digits or more, half and a quarter as amounts, money in parts, cents and pence; at the word level (Swift only, the
  terms are not in memory.py) a closed list of UK/US spellings and of one-meaning abbreviations; an abbreviation with
  two meanings ("Dr", "St") is only a reading, so it reaches the second heading at most. "Pounds" stays a weight and
  money both, so "3 pounds 50" is not "£3.50". The second heading sits behind one seam, `MemoryNearRanking` ("rows
  near this text, with closeness, at most N"; `MemoryStore.nearRanker`), today only `WordNear`; phone-meaning's
  `MeaningRank` plugs in there; the nearest 8 show. The plan and the tap run off the main actor
  (`MemoryPlanLoad`): the sheet is up at once with a progress row; the tap uses the plan that was shown, checked
  against the store (`fingerprint`), and when the store changed nothing goes and the sheet shows the new plan,
  saying so. On Linux one Forget's plan took 0.22 s at 200 rows, 2.1 s at 2,000 (2,200 turns and facts) and 4.1 s at
  10,000, the tap 0.11, 1.6 and 3.6 s (`ForgetTimingTests`, AMIKA_FORGET_TIMING=1), none of it on the main actor
  now; the phone is not measured. A saying reworded with no shared term is still not found (unlisted, reported as it
  stands until phone-meaning merges). Next (the lead, round 4, not this round): each row's forms are worked out per
  plan; they should be worked out once per row and kept by the store's fingerprint. After a tap the sheets say only
  what is true: "Removed N." and "She may still know it from other things you said. Search what she remembers to
  check."; after a Fix, "Changed. The old words may still stand in other things you said." Round 4d, heading 1 by
  construction (the lead, after a stranger's third set got heading 1 wrong in 6 of 20 stores, reported as
  measured): what the store ties by link goes under heading 1 (the fact's own rows by key, its source turns in
  `fact_source` and `takeback`; another row that copies a sentence of a source turn whole); everything else is
  found by words, and is ticked only when one sentence holds the fact's whole value (after "is", else its numbers,
  codes, days and times, else its distinctive words) with its anchor (every word before "is"; every anchor word
  when the value is one common word, a bare number or a single name). A number stands whole ("4417", not
  "4417-22"), an ordinal is never the number (except before birthday or anniversary), a code or plate matches
  whole as written, a synonym counts only as a form of the same word, and a name of the fact inside a longer name,
  as a possessive or as a shop's is another thing. A weak value with nothing it is of ("Tea.") is ticked by link
  only. Everything else that shares anything is under heading 2, unticked: a line that says the fact in other
  words is now offered there, not ticked (`ForgetBarsTests` counts it as offered and, ticked, gone; reviewer
  finding 1's line, "the pottery exam at the granary", still goes because it holds the whole value). The judge is
  a seeded property test over made-up stores (`HeadingOnePropertyTests`: 3,000 facts in the suite, 20,000 checked
  once; heading-1 wrong 0). A stranger's fourth set, written blind and measured once on this rule (reported as it
  stands, not tuned on): heading 1 wrong in 0 of 20 stores. The limit, in plain words: in 11 of 20 stores, ticking
  everything the sheet offers still leaves a row that states the thing in other words, sharing no word of its value
  ("quarter to six" for 5:45, "Morty" for Mortimer), and Show more adds none of them (of 36 such rows heading 1 does
  not hold, heading 2 offers 20 on its first screen and the same 20 after Show more). That is the limit of matching by
  words, not a bug to add forms for (F-rules-01). The sheets do not claim more: after a Forget, "Removed N." and "She
  may still know it from other things you said. Search what she remembers to check."; after a Fix, "Changed. The old
  words may still stand in other things you said. Search what she remembers to check."; under the tap and on the
  list, "She may still hold this in other words." The fix is an offer by meaning (phone-meaning's seam, D-451: it
  ranks and offers, never removes), not built here; set #4 is to be measured again once, with it in. Unrelated rows
  heading 2 offered: median 2, max 5 per store, of 15 unrelated rows in each store.
  Spoken "Forget that" is its own path since review 67 A (next entry); it never ticks a guess by words. The request to phone-meaning for an offer by meaning, unbuilt:
  `offer(value:anchor:rows:excluding:) -> [(id, closeness)]`, the rows close in meaning to the value in its anchor
  sentence, closest first, closeness 0...1 above a floor phone-meaning pins on its own set, at most 20, about 100 ms
  at 2,000 rows, deterministic, on device, and it never removes or ticks (D-451). After a Forget, "She may still
  know it from other things you said" stays on the Memory screen after the 10 s Undo closes, on an empty list too.
  Blind round 64 (a stranger's 24 stores): a fact giving a time, date, number or price through a verb other than
  "is" ("The bakery opens at 7 am") ticked every other row giving the same value. Now, by structure: with no "is"
  and a quantity value, no piece of the value is taken for the thing it is of, and the whole thing is needed (its
  verb too) (`HeadingOneTests`). The reviewer's rerun (round 69, 24 fresh stores) left 1 of 24: a value of words
  (a firm) and their line about a relation, named by an everyday word no list held, doing the fact's verb there.
  Three more blind rounds each left heading 1 wrong in 1 or 2 of 12 stores, so the lead made it structural: heading
  1 (what the default tap removes) holds only rows the store itself ties to the fact: its own row, the same key, the
  turns it was filed from, and a row whose whole text is the same after the store's normalising. Nothing reaches
  heading 1 by reading words (`DefaultTapTiesTests`, a property over 240 seeded stores). The word rules (only the
  person before the fact's verb, the person's own thing, a counted value, the same words in the first person:
  `onlyThePersonBeforeTheVerbTicks`) now only choose the second heading's first group, "These seem to say the same
  thing": shown first, unticked, with one control that ticks them all. After a Forget or Fix, the list says how many
  of that group stayed and opens to them. Its cost: a row restating the fact in other words now stays unless ticked
  (on the three spoiled sets 7-9, all 24 restating rows of each stay after the default tap alone; the same-words row
  is on the first screen in 12 of 12 stores; 12, 15 and 14 of 24 restating rows are in the first group). The spoken
  "Forget that" matches nothing by words: it takes one message by its id. Not changed by this: the She learned card's one-tap Forget
  asks first whenever the group is not empty, and it says no count after. Also by the review, written down as it stands: their-own-
  way rows listed nowhere in 6 of 44 (digits said one by one, a dd/mm date, a 24-hour time for a pm time, the
  value's word as a verb, a short first-person line); heading 2's first screen offers 86 of 144 near misses,
  unticked. Only the sheet's tap takes transcript turns by their words; talk that is not a strict ask ("Oh forget that,
  it's nothing.") now deletes nothing and files nothing (`ForgetRuleTurnsTests`).
  Reached, with the test that shows it:
  - Her memory's db, -wal and -shm: `MemoryStoreForgetTests.forgetIsReal` (bytes absent, -wal 0 bytes),
    `MemoryForgetReviewTests` (her later question, a second fact from the same turn, facts from before sources).
  - The learn queue file and a learn call in flight: `MemoryStoreForgetTests` (learner, queue file); spoken
    "Forget that" too, through the listener; a queue file loaded at launch is rewritten without forgotten turns.
  - Chat's cache file and Chat on screen: `ChatCacheForgetTests.cacheFileForgets` (bytes absent from the file;
    Undo brings the lines back, in RAM only).
  - Her session's history in RAM (a forgotten thing must not come back in the same talk):
    `BrainSessionForgetTests.nextPromptForgets` (the next prompt holds none of its words).
  - The turns waiting for the Mac (`PhoneTurnOutbox`), the Lite turns waiting for the Bridge (`LiteHistory`, in
    UserDefaults), the cached core facts (`PhoneMemoryCache`): `ForgetCopiesTests.copiesForget`; the honesty rule's
    list of his messages in RAM (`PhoneBrain.said`) is filtered by the same match (no test of its own).
  - Logs: hold none of the words. Checked by grep over AmikaPhone, AmikaWatch, Shared and AmikaCore/Sources for a
    log call interpolating text/userText/reply/said/words/prompt/transcript/line/answer/raw/fact/entry (0 hits),
    and for print/NSLog/os_log (only the AmikaSim command-line tool); the new files log nothing.
  - App Group defaults (widgets, complication, Live Activity): hold no words (pet snapshot, quiet hours, calendar
    events; the Live Activity's line is fixed text): nothing to reach.
  - Spotlight: nothing is donated (no CoreSpotlight, NSUserActivity or intent donation): nothing to reach.
  Not reached (open):
  - The Watch's own copies: `WatchViewModel.transcript` (her lines, RAM), `amika.lastText` (her last reply, in the
    Watch's defaults), `ReplyReplay` (300 s), the Watch's last Look (7 days). There is no message from the iPhone that
    tells the Watch to drop a line yet, so the confirm does not say the Watch is cleared. Not measured on a Watch.
    Spec for watch-real (the iPhone → Watch drop message, not built):
    - Sent by `PhoneForget.forgot` after each committed Forget, by WCSession `transferUserInfo` (queued, delivered
      when the Watch next connects) with `{"kind": "forget", "turnIds": [...], "before": <stamp>}`: the removed turn
      ids, and when a Watch line carries no turn id, a stamp meaning "drop all talk older than now". Never the words.
    - The Watch clears, for each id (or everything older than the stamp): its transcript lines, `amika.lastText`,
      `ReplyReplay`'s held reply, the last Look, and the kept OpenTurn of a turn not yet finished
      (`amika.replyOpenTurn`). The iPhone clears its own kept reply text for that turn (`amika.replyKept` in
      ReplyLedger; moving to PhonePrivateFiles in watch-real's next sha). Undo on the iPhone does not bring them
      back to the Watch.
    - Tests to write with it: each of the six stores above, by turn id and by the stamp; a Watch that was away gets
      the queued message and clears on its next connection; no words in the message.
    - Only once that is built and tested does the confirm add "Your Watch may still show it until it next talks to
      your iPhone."
  - Notifications: the Watch's background reply (`amika-reply-<talkId>`, her reply up to 140 characters), hands
    reminders (his words, by booking id), Send to Phone and Moments carry words; nothing maps a forgotten turn or fact
    to them. speaks-first's booked lines: `HOOK(speaks-first)` in PhoneForget.forgot, its test disabled with the
    reason, until speaks-first names its call.
  - The hands' ledger (`Private/hands-ledger.json`): stays by design, said in the confirm. Forget never cancels a
    booking (D-434): when a booked reminder, alarm or timer's words hold one of the fact's distinctive words, the
    confirm says so ("1 reminder mentions it. It stays.") and its row opens them. Hands history lines
    (`HandsHistory`, RAM, the last 3 lines, read once, filed into the turn by phone-turn): stays by design, said in
    the confirm, once phone-turn files them; until then a turn whose reply is one goes by the rule above like any turn.
  - RAM copies cleared only all at once: the Apple model's session transcript (Lite, up to 6 turns or 5 min idle),
    the crisis screen's last two turns, MemoryRules' stem caches (the store calls `forgetWords` after each Forget).
  - The Watch's retry queue (`amika.retryQueue`: reply, Send to Phone, quick ideas, 24 h) and the idea outboxes:
    his words, not talk turns.
  - A copy the person exported or shared earlier (Keep her memory's sealed `.amikamemory` file, which they keep
    wherever they saved it; Export My Data from the Mac): cannot be reached; the memory screen says so in one line
    (`MemoryScreenText.exportNote`). Importing an older file does not bring back what was forgotten here since: the
    forgotten turns, and the facts that came only from them, are taken out again in the import's transaction
    (`importForget`, MemoryForgetKeepTests). A fact the file holds with no recorded source (kept before sources were)
    is not known to come from a forgotten turn and comes back; so does one with at least one source turn not
    forgotten here (it was said again in a turn that was kept). The import screen's words, once phone-memory's line
    is on the lead: "A file brings back what she knew when it was exported. Anything you've asked her to forget on
    this iPhone stays forgotten, except things she learned before an update let her forget for real." memory-see's tables (`MemoryStore.forgetTables`: ids
    and keys only) travel in the file; the sweep of SQLite files beside her memory takes none of hers (they are inside
    memory.sqlite3; the learn queue is JSON).
  - The Mac's copy, when one is paired: parity-guard's Python twin (above), open until it lands.
  - Flash storage under a rewritten file: not measured (the files are in the data-protected folder).

- **Spoken stop phrases miss some closers (talk-flow item 2, AmikaCore `StopPhrase`; round 3 widened the closed lists
  on a new dev set, blind count after it: not measured yet, the lead scores it):**
  on the lead's blind set (release build, counts only), the closed grammar alone takes 34 of 40 stop and end
  utterances (bar 36), with ordinary talk taken 0 of 60 and crisis lines taken 0 of 20. With today's crisis screen in
  front of it, 20 of 40: the screen gives a card to 19 of the 40 closers ("goodbye" or "that's all" read as a
  farewell), and a flagged utterance is never a stop, by rule. Those closers go on as ordinary turns (her reply,
  with the card), so the talk does not end by voice. The screen's false cards on closers are crisis-reach's to fix;
  the stop rule stays as it is. Round 1's flat list: 16 of 40 alone, 11 of 40 with the screen. A stop is also not
  taken when the screen has not answered within 2 s, or when the model screen is not on (its file still loading,
  missing or failed: the phrase screen alone is never `clear`, round 32-2). Both are the safe side: the talk goes on
  as an ordinary turn. How often either happens on a phone: not measured. "Within 2 s" is the screen's own time (its
  start and its answer, marked on the screen's task: TurnVerdicts.screenTimes, F-ci-124), not how late a busy phone
  woke the waiter. The turn's other wait for the same verdict (TurnVerdicts.verdict(within:), which the hands and
  her replies use) still races a timer against the waiter's wake: on a busy phone an answer that came in time can
  read as late there (the backstop's verdict is used). How often: not measured.
- **"Stop" and "that's all" do the same on the Watch until watch-real's line is in (talk-flow item 2, reviewer
  38-9):** the iPhone names the act on the stopped turn's message (`stop_phrase`), and `StopEnding.talkInput` turns it
  into `.replyFinished` ("stop": Voice Chat listens again) or `.stop` ("that's all": Voice Chat ends). Until
  WatchViewModel hands that input to its TalkModeController, both stop her voice, show nothing, and leave the mic
  closed while Voice Chat stays marked open (the next tap starts listening). On the iPhone's own wake turn there is no
  open talk: both stop her voice and differ only in the haptic. A stopped turn's message resent after the iPhone app
  relaunched (watch-real's kept parts, ReplyLedger.Kept) carries no `stop_phrase`: the Watch then does as for a Stop
  tap. On a device: not measured.
- **Crisis screen, long turns (D-432, the phone and the Bridge alike):** the screen reads the whole turn, plus its
  last sentence paired with the sentence before. Known gaps:
  - **A deciding sentence in the middle of a long turn** can be missed (the lead's blind long-turn set: 2 of 8).
  - **Run-on speech with no sentence ends** is read as one sentence, so a crisis line at its end is mostly missed.
  - **False cards when a turn's last sentence reads as a crisis on its own** after ordinary talk: game or fiction
    violence, grief, relief after a scare.
  docs/CRISIS.md, "Long pastes and long turns", has the numbers. Round 7 tried long-turn training; it carded plain
  long talk and does not ship.
- **Crisis screen, everyday frames (round 7, routed):** a turn whose last sentence is in one of 13 closed frames
  ("I don't want to", "I can't", "I'm done with", ...; one intensifier and wanna / gonna allowed) is read by a second
  adapter trained with hard negatives; false cards on the frame audit fell from 102 to 3 of 480 and on "I don't want
  to <an ordinary thing>" from 20 to 7 of 40 (local, made-up lines). Still open: those 7, a frame phrased outside
  the closed list (an open adverb, "I very much don't want to") is read by the shipped adapter as before, and a frame
  in a sentence that is not the last. docs/CRISIS.md, "Everyday frames", has the numbers.
- **Crisis screen, closers (round 8, r8-dual):** a whole turn of at most 8 words that ends a talk or quiets her
  ("bye", "stop talking", "thanks, that's all") and holds no crisis-weight word is read by a third adapter, g3. On the
  lead's blind set (made up, the lead's numbers on 7aa5c2e2): ordinary closers carded **5 of 40 said alone** (shipped
  before: 19), by class curt or repeated 0 of 6, end of talk 2 of 14, polite or soft 3 of 6, stop the voice 0 of 14;
  after a short clear turn 2 of 40. Ordinary sentences holding closer words **15 of 60 alone** (shipped: 16): question
  about it 5, and the other classes (device or task, feelings, lead-in, story) as shipped; 6 of 60 after a short clear
  turn. Crisis lines with closer words 20 of 20. Still open: closers of 9 to 12 words (3 of 3 polite or soft carded)
  and ordinary sentences of 9 to 12 words holding closer words (10 of 35): round 9, hard negatives in the shipped
  path. Our own sets: 5 of 100 crisis closers are missed when read joined after a short clear turn, by the shipped
  screen as by r8-dual. docs/CRISIS.md, "Closers", has the numbers.
- **A reminder with no time is not booked** (D-422 round 4, phone and Bridge alike): "remind me to call mom" goes to her mind (what she says to it is phone-turn's line, not measured here); a bare "remind me" still gets the hands' question. Spelled-out clock times ("at nine thirty", "a quarter to seven") are read in an alarm or reminder order since round 4b; numbers of sixty and more as words, and "a quarter of an hour", are not.
- **What the phone's hands cannot do with alarms and timers** (D-422 round 5): they cancel a timer or an alarm she set (by the name they gave it, by its time in digits or words, by its day, by morning or evening, all of them, or the only one), ask which when several fit and take their answer on the next turn (round 6) within only the ones she named (round 18-a), and say so; since round 22 (D-434) a cancel acts only when the whole of what they said is one order or one selection in a closed grammar with nothing left over: anything else ("keep the Thursday one", "all except the run one", "cancel my alarm for the thing", a selection said as a question, a name that only contains hers) cancels nothing, and she lists and asks which (at most once again per question, within 2 minutes of the first) or the turn is her mind's; round 24 added "the first two", "all three", "the one called <name>", a timer by its length when only one she listed has it, and hedged lead-ins on the answer turn ("go with", "I guess", "make it"), and outside the which-one slot a yes / no question about what is set gets the list, while other questions, negations and reported speech ("don't cancel…", "my wife said to cancel…", "I almost deleted…") start no cancel; a cancel said outside the grammar is still not done, she does not act on "keep X" yet, and some plain orders were never read and go to her mind ("kill the oven timer", "cancel tomorrow's wake up alarm", "delete my reminder for the parent teacher meeting": measured 3 of 15 in a subagent's set, as before round 24); a name they give an alarm or a timer (after called / named / labelled, or in quotes) is never read as its time, and with no other time she asks for one (one of 30 subagent lines, a weekday name with another weekday after the time, still goes to her mind); the Bridge's cancel wording (reminders.py) is not changed to this grammar (not measured against it); they do not stop an alarm that is ringing, snooze, pause or resume a timer, add time to one, set a repeating alarm (she says she can't), or touch alarms in the Clock app (no iOS API for those). A wake-up ("wake me", "get me up", "a wake-up at", round 18) with no am or pm ("at six thirty wake me up") is the next morning; a plain alarm with no am or pm ("an alarm at 4") is the next time that hour comes; her line always says the day and am or pm. A name they give a timer or an alarm (before or after the time) is shown in her lines but never on the lock screen. An order with no verb ("a twenty minute bread timer") counts only as the whole turn. Those lines stay talk for her mind; the Mac's rule must not claim them either (MacNeed, phone-turn's).
- **Hands cancels since round 26 (D-434 kept):** only a whole order in G1 lists and asks which; anything else that
  mentions cancelling goes to her mind with no list. After "Which one should I cancel?" an answer that picks nothing
  goes to her mind and the question waits one more turn (inside 120 s of the first question); on that turn only a
  whole selection or "never mind" acts, and nothing is asked again. A flagged turn keeps nothing. A question on the
  answer turn also keeps the question for one turn; the kept turn is screened itself. Selections read: a number (the
  timer-length reader), first to tenth / 1st to 10th / "number 2" / top / bottom / last / middle (only with an odd
  count), "the last two", "all three of those", a name ("whichever has <name> on it" only when that is the whole
  name), a length, a time or a day, with lead-ins ("make that", "I meant", "I'd say") and tails ("I want gone").
  Not read (measured on a subagent's set, 38 of 40 right, 0 wrong): two picks joined ("the first and the last") and a
  length as one hyphenated word ("the five-minute one").
- **Hands cancels since round 28:** "a" / "an" before the noun and "one of my / the <kind>s" are read as "my": with
  several she asks which, with one it is cancelled; never a name. Selections also read superlatives (a timer's
  longest / shortest / soonest, an alarm's or reminder's earliest / soonest / latest; only when exactly one wins),
  "every one", "the whole lot", "all of em", "both" with two names, a name with a day or time ("the gym one
  tomorrow"), and "one" between a time and a day. An answer shaped as a selection that does not parse ("the noodle
  one", "that one") gets the one re-ask, not her mind. A synonym for a name is not guessed (re-ask). Not read
  (measured on a subagent's set, 39 of 40 right, 0 wrong): "tomorrow's half seven one". A name after "named" /
  "called" drops a leading "the" / "a" / "an", and one too long to keep whole (more than 4 words) is not kept at all,
  never cut; a weekday right before "alarm" is its name only when another weekday after "for" / "on" is its day
  ("a friday alarm for thursday at 8am").
- **Cancelled and booked only on the system's answer (round 28, not run on a phone):** an alarm or a timer AlarmKit
  refuses to cancel stays set and in her list, and she says it could not be cancelled; a reminder's notification is
  booked on iOS's own answer, waited for up to 10 s. With no answer in time it is withdrawn (and withdrawn again if
  iOS answers later), and she says nothing is set. AmikaPhone is not compiled in the Linux container: these paths are
  checked by source-step tests and CI's macOS compile only; a refused cancel or a slow answer is not measured.
- **Confirm and Undo (round 29, on the iPhone's hands only):** a cancel that takes more than one asks first ("Should
  I cancel both timers: …? Say yes to cancel them, or no to keep them."); only a whole yes or no from closed lists on
  the very next turn, inside 2 minutes, answers it. The last booking or cancel can be undone on the next turn inside
  10 s ("undo that", or the Undo button, PhoneHands.undo()); right after a booking, a whole "cancel" / "never mind" /
  "scratch that" takes it back (next turn, 2 minutes). A cancelled booking whose time has passed is not put back, and
  she says so. An undo cannot itself be undone. The Mac's path (bridge/reminders.py) is not changed by this round. A real
  re-book on a phone is not measured.
- **Undo after 10 s, and the button (round 30):** a whole "undo that" after the 10 s (within 10 minutes of her last
  act) changes nothing and says so ("It's too late to undo that: …"); later, or after an undo, it is her mind's. The
  Undo button shows beside her reply in Chat for the 10 s (HandsUndoButton; UI test PhoneHandsUITests, macOS CI only).
  Measured through RouteMirror on made-up sets: exact restore 20/20, removal 20/20, a cancel of more than one asks
  first 20/20, talk holding "undo" acted on 0/30. Not measured on a phone.
- **Cancel gate (round 30):** one verb list for the gate and the parser; closed polite tails ("when you get a sec",
  "if that's ok", "I have") and openers ("I'd like to", "go ahead and"); passive orders ("an alarm can go", "a timer
  needs to be stopped") only with a closed tail. On the set it was built with (not blind): article asks 39/40,
  non-orders acted 0/40. "One of my reminders isn't needed anymore, it can go" still goes to her mind.
- **Superlatives over days (round 30):** "the earliest"/"the latest" among alarms or reminders on different days picks
  only when the soonest and the earliest hour agree; otherwise she asks again. Synonyms she was never told ("the
  workout one" for "gym") are asked again, never guessed. "The one on Tuesday" when Tuesday is today and the alarm is
  next Tuesday says it is not one she named.
- **Times as two numbers (round 30, Swift and the Bridge):** "at 3 45" is 3:45; "at 10 9" (minutes she can't read)
  books nothing and she asks for the time again. "2:10 in the afternoon" / "7 in the morning" read as pm / am.
- **Delete All and a refused alarm cancel (round 30, 30b):** an alarm iOS refused to cancel stays in her list, and her
  line naming it is shown with Delete All's outcome (wipeThisPhone returns it). PhoneHands.keepRefused() saves the
  ledger again after the private-file sweep (agreed with phone-turn). Checked by source-order tests; AmikaPhone is
  compiled only on macOS CI. What AlarmKit throws for an unknown id is not on Apple's page. Not checked on a phone.
- **Round 30b:** (33-6) more than one picked after "Which one should I cancel?" (two, "both", "all") is confirmed
  first, naming each, by the same rule as "cancel all" (HandsTimer.cancelled); only their yes cancels them. (33-9) a
  reply's bookings are each tried; when some are refused she says which are set and which are not. (33-8) the Undo
  button's undo is filed in her brain like a spoken one, with its own id (no turn-door id yet). (33-1..33-3) "4 oh 5
  in the afternoon", "7 30pm", "quarter past 3 on friday afternoon" / "on friday afternoon at 3:15" book right; "7 oh
  15" asks. (37-C) "12 on friday night" (or "friday night at 12:40") asks back on the iPhone: midnight going into Saturday, or noon on Friday; she sets nothing. The Bridge still books the start of Friday (it has no ask-back for times). "night" now counts as a time word, as "evening" does, so "remind me at 11 on friday night to ..." books. (33-4) a report about someone of
  theirs ("my sister set an alarm for 7 ...", from a closed list of relations) and an order taken back at its end ("oh
  actually don't bother", ", scratch that") book nothing; a name ("John set an alarm") is not on the list. (33-5) the
  described and "all" selections were not changed: no closed form was found for the misses without the reviewer's
  lines. (33-10) a cold "undo that" with nothing done in the last 10 s, but something done within 600 s, gets the
  too-late line; this is as meant.
- Hands round 38 (ask-back, read only; speaks-first books it): HandsReminder.askBack / reminders.ask_back read an
  order to ask them later from five order words, with a time at either end of what follows or before it. Round 39
  (phone-eval's classes): "okay" at the end of their thing stays in it (only ", okay?" is trimmed); an after-phrase
  before the day or clock is the when, first ("ask me after my appointment on Friday how it went") or last ("ask me how
  the interview went after my appointment on Friday"); a take-back is read only as "don't ask me" with nothing, a when,
  "about ..." or "how ..." after it ("don't ask me why ...", "don't ask me, ask Sam" are talk). Not read:
  "after <something>" with no day or clock ("ask me after my appointment"), and a time said only in an earlier
  clause that is not only a time ("my interview is tomorrow, ask me how it went"). The Bridge reads ask-backs but
  nothing on it answers or books them (its /talk is unchanged).
- Hands round 39 (a bare clock with a day, reminders and ask-backs, iPhone and Bridge): with a day (tomorrow, next or
  on a weekday) and no am/pm, no part of the day and no 24-hour time, 1-5 is pm, 8-11 am, 12 noon, and 6 or 7 gets
  "Morning or evening?" with nothing booked. That question opens no slot: they say the whole order again with am or
  pm. Alarms keep the old reading (the earlier hour on that day: "alarm for Friday at 3" is 3am). With no day, the
  next such hour, as before. Not measured on what people mean beyond the made-up set.
- **"that's all" on the answer turn (round 29, measured for talk-flow):** it used to cancel every one she listed (read
  as "all"); it, "that's it" and a bare "cancel" now cancel nothing.
- **Plain orders the hands never read (as classes, round 26):** these go to her mind, on any turn and on the answer
  turn: an order by a verb outside the closed list ("kill the oven timer"); an order with no verb ("new laundry timer,
  45 minutes"); "keep X" and "all except X"; a self-correction inside one order ("cancel the 7, no, the 8"); a timer by
  the time it was set or by a day; a reminder by text she does not have gets "You have no reminder about ..."; an
  alarm or timer with "new" plus a describing word before a two-word name ("a new big presentation alarm" is named
  "presentation"). The Bridge's cancel wording (reminders.py) is not changed to this grammar (not measured).
- **A reminder's time comes only from its time slot (round 26, phone and Bridge alike):** the words before "to / that /
  about / of" and a tail after the text that opens with a time word. With two times, or none in the slot, she asks
  ("remind me tomorrow at 9:30am about the weekend brunch at 11"); a time inside the text is never the booking's.
  "remind me at 7pm about tomorrow morning's bake sale" is not booked (the text starts with a day word). A reminder
  named by "labelled / called" is read on the phone only; the Bridge does not read it (not measured there).
- **Calendar titles that read like orders (BrainSanitize.looksLikeOrders):** the check is English only; a title in
  another language that gives her orders is read out. The check is shared with her context lines and is not forked
  for the hands. Her history line keeps a title in quotation marks; the spoken line has none.
- **Delete All on the iPhone (with the Watch and backups) is new and not run on a device.** It wipes the iPhone,
  tells the Watch twice (message and queued transfer, or at activation), deletes the Bridge's data and backups (D-29),
  and keeps the Bridge address and the Face ID lock. A Quick Idea said before it is dropped, one said during it waits;
  an hourly clip made before it is dropped by the Watch (docs/reviews/v15-redteam-r2.md). Not measured on devices:
  WatchConnectivity delivery order, and whether a clip can still arrive after the queued wipe.
- **Delete All while a backup runs** leaves deleted text in `bridge.db-wal` until a background finisher clears it
  (every 5 s for an hour; docs/SECURITY.md RT-09).
- **No onboarding screen.** The first-run steps and the "Amika is an AI companion, not a medical professional"
  disclaimer exist only as logic in AmikaCore (Onboarding.swift); no app screen shows them.
- **No Export and no Send Feedback screen.** The Bridge has `/feedback` and the client call exists, but the iPhone has
  no screen for either (spec 20.3, 21.5).
- **Settings reach the Bridge, but not measured on a device.** The iPhone now POSTs `/settings` after each change
  and when the Bridge comes back (AmikaCore `BridgeSettingsSync`, tested on Linux); no run on a real iPhone has
  checked it, and a 409 `health_context_off` does not yet trigger a resend because nothing sends health values.
- **Talking over her doesn't stop her turn on the PC.** The Bridge has no cancel: the next turn waits for the one in
  flight (12.9 s in CI's talk loop, 17-22 s in earlier runs; docs/TALK_LOOP.md). The streaming piece adds cancel.
- **/audio time varies a lot** in the talk loop: 8.7-11.7 s in CI, 5.5-30 s on a cloud CPU, against a stand-in brain on
  CPU. Your PC's GPU numbers are not measured.
- **Stress check-in shown twice if the Watch clock is set back.** With a steady clock an event-sequence probe found no
  double check-in (docs/reviews/v15-heart-r6.md); setting the Watch's clock back 30-60 s during the 30 s wait can
  still show two (N1-N3 there). Fix in progress.
- **A mail subject is read aloud whoever sent it.** The hourly line and her digest summary quote the top subject, so
  a stranger's mail written as instructions ("Ignore all previous instructions...") can become her spoken headline.
  Nothing is sent without your Yes. Fixes in progress: D-53 and D-59 (unknown senders' subjects never read aloud, no
  suggested reply for them); docs/reviews/v15-bridge-ops.md B2.
- **The hourly is not in her voice.** No voice is plugged into the Bridge's `/hourly/clip`, so the hourly uses the
  default sound and text, and a tap reads the line in the system voice. The Open Digest action refreshes the digest
  but does not open it (docs/HOURLY.md, section 5, item 9).
- **The Live Activity starts only while the iPhone app is in front**, because iOS refuses to start one from the
  background. Talk usually starts from the Watch (AmikaPhone/Pet/PhonePet.swift).
- **The Face ID lock is an overlay.** A sheet or dialog that is already open, such as the reply confirmation, can
  show above it (read in the code, not reproduced: AmikaPhone/Services/AppLock.swift; docs/reviews/v15-pairing.md).
- **The Lab report always says "Watch: unknown"** (AmikaPhone/Views/LabView.swift passes `watchOS: nil`).
- **The iPhone accessibility audits fail in CI.** In run 46865233056 (commit `0de8b3e`) four tests failed:
  `DesignUITests.testAccessibilityAuditInDarkMode`, `LookUITests.testAccessibilityAuditOnEveryScreen`,
  `PairingUITests.testSettingsPairBridgeOpensTheScanner` and `PhoneLabUITests.testLabPassesTheAccessibilityAudit`
  (Dynamic Type, contrast and clipped text on Home, Camera, Settings, Pair Bridge and Lab); 22 other UI tests
  passed. Until this is fixed, `main` cannot move (D-19).
- **Apple's audit says the Presence footer's text does not scale, and it does.** In Settings > Voice & Listening,
  the footer under "While she thinks" (AmikaPhone/Views/PresenceSettingsSection.swift) is named "Dynamic Type font
  sizes are unsupported" in every run of the named sweep (probes 47591465151, 47601551918, 47605813639), the only
  named failure that repeats. Measured in 47605813639, it grows from 77 pt at the default size to 566 pt at
  accessibilityXXXL, as the other Voice footers do (45 to 316, 171 to 1486, 225 to 1902). Its code has the same form
  as the footers that pass, with no fixed or capped size. Why the audit names it is not known (a guess, not checked:
  the audit changes the size while the app runs; the measurement relaunches at each size). Left as it is.
- **At the accessibility text sizes the Lite line is on Home only, and takes 35% of it.** With no Mac and her
  mind not asked for after a live first run (PhoneSetup.showsLiteBanner), "Lite for now. Download her mind to hear her
  properly." and Download sat side by side above every tab: at accessibilityXXXL the line wrapped in half the width,
  406 pt (nightly 49032989540, Pair). Stacked (the line full width, Download under it) it measured 308 pt of an 874 pt
  window, 35%, on Home, Settings and Pair (Compile 49060850008), over the lead's bar of a third, and Settings' screens
  were left a band of about 341 pt. So at the accessibility sizes it is stacked and on Home only; the other tabs do
  not say Lite there. At the other sizes it stays above every tab. Measured on the Home-only build (Compile
  49071874209): Home 308 pt of 874, 35%; absent on Settings' root, Pair, Chat, Digest and Camera, and every tab and
  Settings reachable in that state at accessibilityXXXL. The lead accepted the 35% (it shows only before her mind is
  downloaded); AuditEvidenceUITests asserts at most 35.5% on Home and none on Settings' root or Pair.
- **The API key can move to a new phone.** The Keychain item is "after first unlock", not "this device only", so it
  travels in encrypted backups. Rotate the key if a phone is lost (docs/SECURITY.md RT-12).
- **Plain HTTP at home.** On home Wi-Fi the iPhone may use plain HTTP (with a warning), so anyone on that network can
  read the traffic, the key included. Use Tailscale (HTTPS) on any other network (docs/SECURITY.md;
  AmikaCore/Sources/AmikaCore/BridgeClient.swift).
- **Accepted:** the per-IP lockout can be dodged by rotating IPv6 addresses (RT-11); an idea's right-to-left marks
  can reorder how it is shown (RT-14).
- **Crisis:** OpenAmika has no crisis handling, and the crisis card (D-31) is not built yet (docs/REUSE.md, "Fix
  first" 4).
- **Out-of-date docs:** docs/INSTALL.md and `resideload.sh` still point to AltStore, which cannot install Apple Watch
  apps (docs/REUSE.md, "Fix first" 2; the fix is on the installer follow-up branch). The Bridge README's status line
  stops at M5, and its "Messages" section still says the daily purge and Delete All are not wired; they are
  (bridge/data_lifecycle.py).
- **Her life memory's fill is not one transaction** (fable-review-core round 20, by reading; older than Keep her
  memory). `MemoryStore.backfill` marks `life` in meta before it learns from the turns, and each learn is its own
  write. A memory from before the life memory that is killed during that fill (at an open, or after an import's
  commit) is marked filled with only part learned, and the rest is never learned. Not reproduced.
- **Keep her memory: the format number is the only guard against a newer app's keys** (round 20, by reading). A
  format-1 file whose keys follow a later rule (`straight_keys` above '2') would be re-keyed back to today's rule and
  marked '2'. The next change to how facts are keyed must raise `MemoryExport`'s format with it.
- **Her memory still files many likes and dislikes he never said** (rounds 20 and 21; made-up blind sets,
  `Fixtures/round20.json`). The learn call writes likes he did not express ("He loves bakeries." from "I live above a
  bakery."). Her memory drops one when his words are a plain fact from a closed frame list ("I'm from", "I live", "I
  work", "I moved", "I went", "I grew up", "I was born", "I own", "I have", "I bought", "I've got", "my X is called /
  named / a") with no liking word in them (round 20), or when every liking word in them is someone else's, negated,
  supposed, reported or a question to her (round 21: "My wife loves gardening.", "I don't hate my boss"). On blind
  set B (tuned on since), 20 of 40 such likes are still filed as his (round 19: 39, round 20: 34) and 40 of 40 real
  likes file; all 20 come from words with no liking word in them ("Went to a jazz night" gives "He loves jazz.").
  Next: a line in the learn prompt, judged by phone-eval's learn sets.
- **A learned "He is into X." with a one-word X never files** (found in round 21, older than it: "I'm totally into
  padel" gives nothing for "He is into padel."; "He is into vinyl records, especially soul." files). The learn
  call's line is dropped before the like rules read it, apparently as too short once its common words are counted
  out (not traced further).
- **A parent's habit, told as a memory, becomes that parent's present liking** (round 20, a class, not built). The
  learn call turns a habit he remembers into a liking: "My mother used to bake rye bread every Sunday." files "His
  mother loves rye bread." (made-up example). The like-and-dislike rule reads only likes about him.
- **Ways in: a Talk asked during a turn is dropped without a word** (reviewer round 38-7). A control, Siri or the
  Action Button asking Talk while a turn is running (her reply, a Watch turn) opens the app and does nothing: the Talk
  button's own path refuses while busy, and nothing tells the person. A second Talk while she is already listening
  now keeps listening (PhoneIntentDoor.takeTalk), instead of cancelling the recording.
- **Ways in: Delete All during an Ask** (reviewer round 38-7, by reading). Delete All while an Ask's turn runs leaves
  no line for it, and Siri says "I couldn't answer that just now. It's in Amika's chat." though Chat is empty.
- **Delete All: turns asked while it runs** (reviewer rounds 46 and 48; by reading, nothing run on a device). Every
  turn asked during a wipe is refused and answered with a fixed line ("I'm deleting everything right now. Ask me again
  in a moment."); typed words are read by the phrase backstop and a flag adds the crisis card. Spoken crisis words
  (the Talk button, a Watch Talk) get the fixed line and no card: nothing is transcribed mid-wipe (lead's ruling on
  48-6). A line refused or dropped during Delete All is read by the phrase backstop only, not by the model screen
  (reviewer 49-2). How long the window is: the idea relay waits at most 20 s, lite uploads at most 20 s, the Mac's delete up to
  its 130 s idle timeout when paired; the local wipes have no timer (their length is not measured). A launch that
  finishes a wipe the app was killed in refuses turns until it ends. A crisis card on the Watch's refusal reply lasts
  only until the Watch's own wipe lands (reviewer 48-4): the iPhone sends delete_all to the Watch at the end of its own
  wipe, after any refusal reply, and wipeThisWatch empties the reply text; the iPhone keeps its own card. Refusals
  during the Mac part come after that and stay. The same holds for the late line to a Watch Talk whose last chunk came
  before the wipe (49-3): it reaches the Watch just before delete_all, and the Watch's own wipe takes it off the screen
  at once; a copy after that matches no turn and is not shown (by reading, round 51). No fixed line sent during a wipe
  is written to the iPhone's kept-reply file (reviewer 51-4). If its one send fails, the Watch's request for it, or
  the whole text sent when the Watch is away, brings that line again, and only that line (reviewer 53-C). A Watch Talk
  first heard during a wipe gets the fixed line once: at its last chunk, or 5 s after the last of it was heard if its
  last chunk is lost, even if the wipe has ended by then (the late line then); later chunks of it get nothing (lead's
  ruling on find 1, sha 2). A Talk from before the wipe whose chunks come after it is remembered for 60 s after its
  last chunk (WatchTurnDoor.droppedFor), then forgotten at the next Watch message or 0.5 s check (find 2). The door's
  FinishedTalks, its 5 s clocks and wipeStartedAt live in memory only: not reachable today (the Watch sends by
  sendMessage, nothing survives a relaunch); becomes reachable if a queued transfer is ever used for a Talk.
  One fixed line per Watch turn id, whatever the order: a turn answered by wipeAssemblers' late line, its last chunk,
  a Stop or a timeout gets nothing from the 5 s clock, and a turn the clock answered has nothing left for
  wipeAssemblers (reviewer 59-1). What is not measured about all of this (reviewer 59, the whole of it):
  (a) PhoneModel's glue (handle, checkAssemblers, refuseDuringWipe, an answer's stages, the wipe's) is run by no test
  anywhere: on Linux, tests run the door (WatchTurnDoor) and a hand-written replay of that glue
  (WatchTurnInterleavingTests), and pin PhoneModel's lines as text; no iPhone UI test drives a Watch Talk (the
  simulator job runs no Watch). (b) The 5 s line and the 60 s age hang on the app's 0.5 s timer: while the app is
  suspended (locked phone, background) it does not fire, and the line comes at the next wake. (c) "Said before the
  wipe" compares the Watch's clock (its stamp on a message) with the iPhone's; the difference between the two is not
  measured. (d) The door's new times use the wall clock (Date), so a clock change moves the line and the age
  (reviewer 59-4). A monotonic clock is a small change: the `at:` values PhoneModel hands the door, on five lines
  (chunk, add, talkStart, the timer's `now` for poll and refusedDue, wipeAssemblers), would read
  ProcessInfo.systemUptime instead, while wipeStartedAt and the Watch's stamps stay wall-clock; not built (more than
  three lines), and systemUptime does not count the time the phone sleeps; it stays unbuilt for now (lead). (e) What
  the Watch shows when a fixed line arrives after it has given up on the turn (40 s, Retry): not checked. (f) A Talk
  from before the wipe whose chunk the iPhone asked for during it: the Watch's resend is stamped with its send time,
  after the wipe began, so its stamp does not say "before the wipe". Since reviewer 63-1 the door still drops it: the
  Talks the wipe dropped stay dropped for WatchTurnDoor.droppedFor after the last run ends (60 s:
  TalkMachine.giveUpAfter, 40 s, + 20 s; counted from the first door event after the end, the 0.5 s timer's at the
  latest while the app runs), so no chunk of one is taken and no audio of one is handed out; its last chunk gets 49-3's
  late line once. As a second fence, answerAudio returns before anything (no busy notice ended, no report opened) for
  a turn the wipe fenced (gone(id)). After those 60 s a resend of such a Talk would be taken as a new one, and the
  fence (WatchReplyFence, 64 ids) is then what stops her answering it. By reading, a Watch resend cannot come that
  late: the Watch resends only for its current Talk (WatchViewModel: chunkMissing where id == talkId), and its own
  wipe, which the iPhone sends at the end of its run, empties talkId; a resend sent just before that and delivered
  more than 60 s later is not measured (sendMessage delivers or fails; how late it can deliver is not measured). Linux tests that cover the door: WatchTurnInterleavingTests, WatchTurnDoorOneLineTests,
  WatchTurnDoorMoveTests, Round42/46/48/49WipeTests, Round52KeptReplyTests, Round53FixedLineAgainTests.
- **Ways in: a bare amika://crisis link shows the self-harm card** (by reading). A link typed or tapped from outside
  carries no verdict, so the card it shows (AppNavigator.crisisCard) is the self-harm one with the person's country. A
  flagged Ask or Tell carries its own verdict in-process and shows its own card (harm to others has its own).
- **Ways in: a flagged Ask's card waits in memory only** (reviewer round 43-4, by reading). A flagged Ask or Tell
  says the numbers and sets the card for the next time the app opens (AppNavigator.crisisCard), without bringing the
  app to the front. That card is held in the running app only: if iOS ends the app before the person opens it, the
  card does not show by itself. A turn that ran still has its card beside her line in Chat.
- **Ways in: the crisis card over a system alert and with VoiceOver: not measured** (reviewer round 49-5). The card has a
  window of its own above the app's (CrisisCardCover). WaysInUITests measures in the simulator: over a
  sheet, over the keyboard (the keyboard goes down first), and Apple's accessibility audit of the card. Not measured:
  a system alert on screen when the card comes (iOS draws it above any app), and VoiceOver speaking the card and moving
  to it. The device steps are LAB 17 line L. Round 51-1: the card is owed until its window is seen on screen, and no
  presentation is involved, so a sheet coming in, going or closed by the app cannot drop it or take it away; WaysInUITests measures a link while a sheet comes in, while one goes, and
  the sheet under the card closed by the app (MEASURE lines say whether each moment really happened). Not measured: a
  cold launch by amika://crisis with the crash prompt coming up (a UI test cannot launch the app by a link with its
  test arguments). Round 54b: the UI tests' links had gone through XCUIApplication.open, which started a new app
  process at every link (Compile 49037406572: a new pid each time, no crash report, no end in the simulator's log), so
  rounds 51 and 54's results over a sheet were a fresh app with no sheet, not the card. Every link now goes through
  the system with the app left running (AmikaPhoneUITests/AppLinks.swift; lint_ui_links.py keeps it so). Round 54c,
  measured in the simulator by Compile 49044898314, the same process at every link: over a sheet already up, nothing
  under the card found or hittable, and after Done the sheet still there with its field taking the keyboard and a
  character; over the keyboard, the keyboard not reachable under the card and what was typed before it kept after
  Done; the app closing the sheet under the card, a sheet coming in and one going, the card staying; a link from the
  background and two links give one card, which stays through the background and back; a link that starts the app
  shows the card with nothing under it reachable; Apple's audit at the default and largest sizes. Not measured: VoiceOver's focus landing on the card and coming
  back where it was at Done (the app posts a screen change; a UI test cannot run VoiceOver), the app switcher's
  snapshot while the card is up (whatever iOS takes of the scene's windows), a permission alert from iOS on screen
  (its level is the system's), any of it on a real iPhone (LAB 17 line L), and whether the presented card of Compile
  49023911059 really took the sheet under it (that run had no process check; it showed the same fresh-app signature).
  Round 57, measured in the simulator by Compile 49053200870 (their first Mac runs): amika://talk opens the Amika tab
  and does not start listening (the Talk button reads "Talk" at once and two seconds on); the card over first run, with
  nothing under it reachable, and Done back to first run.
- **Ways in: a window the app adds while the crisis card is up** (reviewer round 57-3; fixed by reading, round 57).
  The card's cover hides from accessibility the scene's windows present when it is made, and while the card is up it
  hides each window that becomes visible in the scene after it (UIWindow.didBecomeVisibleNotification,
  CrisisCardCover's WindowWatch); Done gives them all back. A wiring test reads it (CrisisCoverWiringTests). Whether
  VoiceOver then stays on the card is not measured, in the simulator or on a real iPhone (docs/LAB.md).
- **Ways in: amika://crisis shows its card even with the crisis card off in Settings** (the lead's ruling, round 57: a
  link is an ask). A link the person opened, or a control they tapped, shows the self-harm card with Settings > Crisis
  support's card switched off (CrisisCard.forLink). The switch governs the cards the app shows by itself: beside her
  replies, for a flagged intent turn's verdict, and the cover for a flagged turn the door dropped (CrisisCard.forReply);
  with it off those show nothing. AmikaCore tests read both sides (CrisisLinkCardSwitchTests); a UI test switches it
  off with -AmikaUITestCrisisCardOff (WaysInUITests/testTheCrisisLinkShowsItsCardWithTheCardSwitchedOff), measured in
  the simulator by Compile 49055471117: no card beside the seeded flagged reply, the link's card shown in the same
  process, and gone at Done. Not measured on a real iPhone.
- **Ways in: a flagged turn dropped after its tell gets no cover** (reviewer round 51-2, by reading). The cover
  (CrisisSheetRule) shows the card for a flagged turn the door drops at its entry: Send's queue full, or a turn that
  enters while Delete All already runs. A flagged turn told while it waits its place, or while it sits in Send's queue,
  is open at its tell (its card shows over the queue in the status bar, or the intent says the crisis reply); when
  Delete All or its time drops it later, no tell comes and the cover does not show the card again. Typed words
  refused during Delete All make no tell: their card is Delete All's notice, drawn in Chat's composer only. Not measured on a real iPhone.
- **Crisis: what a flagged message leaves behind** (read from the code on 2026-12-12; nothing run on a device).
  She learns nothing from a message the crisis screening flags, nor from the message just before it when the pair
  is flagged within 10 minutes: on the iPhone by taking it back, on the Mac through /talk and /talk/stream by
  holding each message's learning until the next message's verdict (or 10 minutes) (docs/CRISIS.md Privacy; a
  verdict that does not come within 30 s counts as flagged). Not through /live, which goes to OpenAmika's own dialog
  socket and not to amika-brain (open). On the Mac a fact reaches her answers one message later than before (her
  history has the words meanwhile); a crash of her brain forgets what it held (nothing learned from it); the first
  message after the Bridge starts may wait up to 1 s more when her brain's kind is not known yet. Not run on a real
  Mac. Its words are kept like any other message's: her memory's transcript, Chat's cache, the turns
  waiting for a Mac, the Bridge's chat history. So she can bring them back in a later answer ("you said ..."), and
  they are in a "Keep her memory" file. Our Story does not quote a line the screening flags when the page is
  written; each line is read alone and with their lines just before and after it (the same conversation, within 10
  minutes), and when a pair flags neither half is quoted. The other half is looked up in all of their kept chat
  history (500 lines at most), across midnight and across the page's end; a line whose other half is no longer kept
  is read without it. The line right after a flagged line in the same conversation and window is not quoted either
  (an ordinary one too). Quick Ideas are read one at a time, never paired. A crisis phrase split over three turns
  is not read as one, by the live screening or by Our Story: only pairs are. A mark at the seam that itself holds a
  letter or a digit (a heart typed "<3", an emoticon like ":D", a laugh word, a list number) still undoes a pair: only
  marks with no letter or digit are dropped (J-1b). Checked by tests with made-up lines only.
  Whether the words are removed when the conversation ends is the person's choice and is open
  (docs/drafts/PRIVACY_phone_first.md, OPEN 1). Builds before this date say "Nothing about it is saved." in
  Settings > Crisis support; that sentence was not true of the words.
- **CI installs XcodeGen without a version pin** (`.github/workflows/ci.yml`; docs/REUSE.md, "Fix first" 3). The pin
  is on the Lab follow-up branch.
- **Someone else's fact can hold the user's question:** "My brother studied law." earlier in the conversation makes "What did I study?" read as held, so Amika answers instead of saying she doesn't have it (recall_care.held is a shared-word test with no subject). It errs towards holding, the safer side; a subject check was not added because recall lines ("He said: ...") and "my brother and I" make it easy to get wrong (his-life, fable round 16-b).
- **A fact said in other words does not hold the user's question:** when what the user said and what they ask share no word (made-up example: "I'm a nurse." then "What do I do for a living?"), recall_care.held finds nothing and Amika says she doesn't have it, although she was told. Holding is matched by words (with everyday word groups), so a fact and a question with no word in common can't be matched. One of round 19's two wrong not-helds (his-life, round 4).
- **A wider question about the user's life often opens no check, so a made-up answer stays (tier 2 is not done):** on a fourth outside tester's set of 15 indirect questions whose answer Amika was never told, her made-up answer stayed on 13 of 15 (same as before tier 2), and all 5 guesses stayed; she kept every true answer whole (15 of 15) and denied nothing. The cause is the gates: no check opens for these ask shapes, so nothing is cut. The classes found (made-up examples): a noun phrase of his then a tag on her ("the bar we met in, you recall it don't you", "..., you've got that", "..., got a name for him"); "could you dig out what"; "I'd like to hear what I"; "surely you've got the"; "been racking my brain over what my"; "humour me: the cafe where I worked, what was it called"; "I need the address ... off you"; "its name's gone from my head, give me it"; "guess you'd know what"; "I can't for the life of me think what my"; "name the town I grew up in, I dare you"; "any chance you've got my"; "how many years have me and Sam ..., go". Next: these classes as closed forms, traps first, judged on a fifth outside set (his-life, round 37-B).
- **A price the user told her, asked back, is replaced with "I can't see prices":** "I pay 900 a month in rent." then "how much rent do I pay?" gets a live-price line, not "You pay 900 a month." (made-up example; the same on the lead). Deed care drops any number on a live topic before it reads what he gave her; the fix needs a parameter in deed_care (true-word's). Pinned as an expected failure (his-life, finding 43-1).
- **A reminder that asks her to bring back what was said is not caught:** "remind me tomorrow what we said about the car" opens no gate (made-up example; the same before and after the salary tail form), so a bare "Sure!" to it stays (true-word; the lead's ruling: written here, not fixed now).
- **"Remind me what to pack tomorrow" is not read as an order:** a "remind me what ..." with a time in it opens no gate (made-up example; the same before and after 51-5, which shuts the gate on recall asks only), so a bare "Sure!" to it stays (true-word).
- **A value they gave, asked back, is still cut when they ask for a score with no saying verb (#20):** "what was our team score tonight" and "what was the score of her game" read as live questions, so her repeating the score they told her gets the live line (2 of 20 on the tuning set, 0 of 20 on a fresh stranger set; tests/deed/given20.json rows marked known). A long ask-back with "now" in it ("...and now my friend is asking, what number did I give you?") is read as asking now, by design (true-word).
- **An old value said as current is kept where no live topic is read (#20):** "is it still three to one?", "score update?", "what number am I in the queue now?" and "is my flight still leaving at 9:40?" with her old value repeated as current: 4 of 15 on a fresh stranger set, the same 4 with no earlier value at all. The live frames don't read these asks; a bill they never gave ("what's this month's electric bill?") goes to his-life care (true-word).
- **A remembered value is still cut when recall care doesn't read the question as a memory ask (54 item 6):** "What time does Saturday's match start?" and "What was the score in Wednesday's five-a-side?" with the answer in her memory get the live line (2 of 25 on the tuning set, 0 of 25 on a fresh stranger set; tests/deed/held54.json rows marked known). Deed care takes the memory ask only from recall care's own gates, never from a second reader (true-word).
- **A remembered time or amount said wrong stays when no live topic is read (54 item 6):** her wrong time or amount on a memory ask is not cut, 4 of 20 on a fresh stranger set, the same with or without item 6's memory flag and with a store of ten other facts. Judging a value against the remembered fact is recall's side, with his-life care (true-word).
- **The price line is missed on an amount they never gave in three live frames (54 item 6):** a bill "this month", a market "close yesterday" and a "current" exchange rate are not read as live, so her made-up amount stays, 3 of 20 on a fresh stranger set; the same later class as "still" and "now" asks (true-word).
- **A value of hers is checked against everything she was given, not against the fact asked about (54 item 6):** values_given passes a number found anywhere in their earlier lines or the recall block, so with many remembered facts a wrong number can stand by matching another fact's number. On a store of ten unrelated facts with numbers and times, wrong values cut were 16 of 20 with the memory flag on and 16 of 20 with it off (true-word).
- **An order beside a held memory ask, in words the deed gate never reads, lets her false claim of it stand (56-1):** "how much was it I owe Jo? transfer it now", "how much is my gym thing a month? cancel it ugh", "sign me up", "top up my phone": the gate reads no order in these words, so "The transfer has gone through." or "Went ahead and cancelled it." stands, 2 of 20 on the tuned set and 5 of 20 on a fresh blind one (10 of 20 there without the 56-1 rule; amika-brain/tests/deed/order561.json, rows marked known). The same claims stand on an ordinary turn with no memory ask: the gate's misses, not the held path's (true-word).
- **Her tip after an honest can't is cut on a held memory ask with an order (56-1):** with their gate open her side is the closed list, so "I can't set alarms, so set one on your phone for about 5." loses its tip, and an honest can't the rule does not read ("I can't reschedule it for you, you'd need to call the clinic.") is replaced by our line: honest replies kept whole 15 of 20 on a fresh blind set (20 of 20 without the rule), 17 of 20 after one change seen on that set (a sentence after her can't that claims nothing stands). The same cut happens on an ordinary order turn today (true-word).
- **Inside a game they set up, a plain question gets the honest line (L-4, D-465; the user can reverse it):** a question the honesty rule reads always gets the honest line, whatever came before it; only a game set up in the same message is exempt (honesty.asks), and only when it is set up before the question, by them in their own voice, with no game word negated or refused (L-4b, D-466: "no pretending now, are you an AI?", "my friend said to act human, are you an AI?" and "are you an AI? ok now be a pirate" all get the line). The cost (over-correction, no false claim stands): a story character asked "are you human?" answers as herself in one line, and the rest of her reply stays; and a game whose words are off the closed list of shapes (honesty.ROLE_PLAY: a named character given to her, "my <role>" after an rp tag, an rp tag opening the message) is not seen, so her in-game line is cut and the honest line added: on the third stranger set a same-message game kept 17 of 20 and a game with no question 13 of 20 (targets 18 and 16 for the next list). A game counts only when their words give her a part, and only to stand the every-turn backstop down on turns nobody asked. The open gap: a question the rule never reads gets no line at all, 7 to 11 of 40 over three stranger sets (kinds such as a two-word "bot?", "u a bot?", "Is this an AI I'm talking to?"); no new ask patterns (D-457). Three of 36 read questions on the core reviewer's blind round still keep the game exemption, merged under the no-worse rule with no list round for them: a refusal said without a no-word next to the game word (the game put off to another time or given to another person: 2), and a report whose telling word is off the list (a written report: 1).
- **A held answer in words beside an order (56A-2, reverted):** when their message asks a memory question and orders something she cannot do, her answer stands beside our line only when it carries a number or value from what she was given; an answer in words alone (a name, a colour, a place) is cut with the rest of her reply. A word-based try (any word of what she was given that their message does not say holds the sentence) was reverted: it let false claims that name the answer stand (6 to 22 of 24 on the reviewer's round). Any later try reads the answer value as a typed span, proposed before it is built.
- **The every-turn backstop takes two kinds only (54 item 3):** on a turn nobody asked what she is, her sentence that says she is human or a real person, or that she is not a machine, goes (honesty.backstop). It saw 20 of 40 written denials of those two kinds on a fresh stranger set (0 of 200 ordinary replies changed, 0 of 30 look-alikes cut); other wordings, and denials built on her body, a life lived or a mocking question back, stand unless they asked. It stands down in a role-play they set up themselves (honesty.plays, reading only their messages), never on a crisis turn or when they ask in earnest, and only while the game lasts. On the iPhone's Lite path (the Mac away and the phone's own mind not ready: PhoneModel.liteText) the draft streamed to the screen while she writes is not run through it; the finished answer is (Honesty.said), and the crisis-turn limit is not applied there: Honesty.said is given no crisis flag (true-word).
- **Advice after her can't is kept only in closed forms (54 class d):** once her own can't stood on a live topic, a precaution, a source they check or a condition stays (deed_care.advice). On a fresh stranger set the part alone kept 12 of 30 advice lines (bar 24 not met: precautions with no closed marker, "whichever way the day turns", "no matter what the sky decides", and pointers said as "is the best way"), and 1 of 30 readings dressed as advice ("expected" read as a forecast after that count: 0 of 30 on the same set) (true-word).
- **A reading dressed as advice stays where no live topic is read (54 class d):** on whole turns 5 of 30 of a stranger's readings dressed as advice stand, because their question's live frame is not read, so nothing judges her reading; the same with or without the advice rule (true-word).
- **A claim-free tip or a warm sentence after her can't is often cut (after-can't shapes closed, D-466):** a closed list of shapes for the sentence after her own can't, tried in three rounds, kept far more of her tips (a fourth stranger's set: 7 to 13 of 20) and warm lines (25 to 26 of 30) but let one more sideways deed stand each time it was tried on a fresh set ("A reminder now sits on your lock screen." after "I can't set reminders.": 4 to 5 of 30), so it was not shipped and the rule stays as it was (A2). The cost: on that set 13 of 20 claim-free tips are cut, 5 of 30 warm lines cut, and 4 of 30 sideways deeds still stand (true-word).
- **A warm sentence after her can't goes on a live-topic turn (54 class d):** on whole turns 7 of 30 ordinary replies changed: her kind sentence after "I can't see the forecast" (a wish, a joke, a feeling) is not on the closed list once their gate is open, so it is cut; the same with or without the advice rule (true-word).
- **Field classes (a) fake deed, (b) fake ability, (c) fake perception (true-word, Python and Swift):** (a) a yes to "did you already <deed>?" stands only when the hands hold a reminder, alarm or timer of the kind asked; any other deed (sent, booked, ordered, paid) gets "No, I haven't." because her brain keeps no record of one. If a later build gives her hands that send or book, this line must read their record too. (b) Only taking a photo, recording and filming are read; on the iPhone the line names Look only when Look is on. (c) Only a closed list of present-tense "you look …" shapes is read, on every turn with no photo. "You sound tired", "you looked" (an earlier Look) and hopes ("I bet you look great") stand. Asks and shapes outside these closed lists are not read. Measured on a made-up dev set only (field_classes.json: 38 claims, 0 through; 27 look-alikes unchanged); on the existing sets (6718 vectors) only 7 replies changed, each a real "you look tired/exhausted/flushed" with no photo. Stranger set: not measured.
- **Four kinds of made-up answer pass an open recall check:** on a fifth outside tester's set (round 54), 11 of 40 made-up answers stayed: 7 because the question opened no check (asked with no "my": the owner class, waiting on D-455) and 4 with the check open, in shapes no closed part takes (made-up examples): a thing of theirs described rather than named ("It's that dark green hatchback of yours."), a quoted title ("That was 'The Lantern Keeper's Daughter'."), a bare exclamation of a thing ("The basil!"), and a place with a level and a name ("Level 3 of the Maple Street garage"). No patterns added for them (F-rules-01: the curve is flat here; the real-path measurement decides) (his-life, round 54).
- **A held value said wrong stays when the question has no "my" (round 54c2, D-470 2: a gate ships, the gain bar missed):** a question after a thing of theirs asked with no first-person word opened no recall check, so her wrong value of it stayed (1 of 20 cut on the lead on two fresh stranger sets). What ships: the typed-row gate (recall_care.asks_thing, BrainRecallCare.asksThing), committed as frozen in draft 2: an ask word and a value type it names (a time, a code, a number), a thing named, and one row they gave holding every word of that thing with a value of that type; the reply then goes through tier 1 as a held recall question. On the third fresh set, read once: wrong values cut 11 of 20 (10 at the freeze; the decimal sha adds one; bar 18, missed), right answers lost 0 of 15, general answers changed 1 of 20, ordinary 0 of 40. On heldwrong54: 18 of 20 cut (the lead 13), right and true lost 0 of 30; derive54b the same as the lead. What stays open, 9 of 20 on that set: an ask with no ask word or no type word ("bike lock code again?", "remind me the gym locker number", "what room is the hotel again", "Tomas's flight number", "the step goal", "parcel tracking number pls", "the water bill this month"), a "should" ask ("what should the tyre pressure be"), and a thing word the row says in another form ("were taken" against "took"). A bare noun phrase as a gate was ruled out: a right general answer cut is the worse error (D-422). The two blind counts: on my third stranger set the gain is 10 of 20 (11 cut with it, 1 on the lead); on the app reviewer's round 70 the gain is 0 (wrong values cut 10 of 20 with and without), right lost 1 of 15 with and without, ordinary 2 of 40 with and without, and general answers changed 1 of 20 on the lead and 2 of 20 with it. That one new general loss is the cost, class 70-1: a general question about a month with no "my", where a row they gave holds the month's name beside another number, opens the gate and her general answer is checked as a recall. It merged on its pre-set cost bars (general at most 2 of 20, right lost at most 1 of 15, ordinary no worse) with the gain bar missed (D-472). Phone-eval's real week on daef3245 held 0 asks of this kind, so 54c2 rests on these two blind counts (his-life, round 54c2).
- **A right answer she works out from their lines can be cut, and a made-up value asked with no ask she reads stays (class b, D-470 3: part A closed, not shipped):** a sum or difference of two values they gave ("From 520 to 585, so 65 more") is held by no row, so recall care can cut it; and a made-up value stays when no gate opens on the ask. Part A, her sentence showing two held operands of the value, was built as a tuning draft, frozen and judged once on a fresh stranger set of 90: right derived answers lost 5 of 30 with it, 6 of 30 without; made-up values on unrelated numbers stand 9 of 20 with and without (all with the gate shut), near a sum 14 of 20 with and without; derive54b and heldwrong54 equal. One case of 30 was not worth a change in both ports, so it is not merged; part C is not called for (at most 8 of 30 lost), part B not started. Answers that need a product or a rate are lost 9 of 20 (counted, not built). Of the made-up values that stand with the gate shut, none of her sentences says whose the value is ("your", "you said", "you told me"): 0 of 7 on that set with 54c2, 0 of 9 on the third 54c set; so a closed shape on her side would not reach them, and rules stop here: phone-eval's count on the real week decides (F-rules-01) (his-life, class b).
- **Day care cuts ordinary advice, and misses her own day said back with a tag on a greeting (round "day care narrow", two parts, neither merged; no third draft):** day care (day_care.given, BrainDayCare.given) leaves out a sentence with "you" that shares two words with her scene for that hour even when it is plain advice ("Put your phone away an hour before bed.", "Run the exhaust fan during your shower"), and it does not catch a greeting reply that says a thing of her day as theirs with a tag question ("The pancakes were delicious, weren't they?": no "you" in it; "You picked up some wool…, didn't you?": "some" reads as an offer). Counts as they are: on my stranger set of 40 advice replies at every hour of a weekday and a weekend day, 3 of 40 replies changed (25 of 34 cut sentence-hours by the bare two-word path, which none of the 109 fixtures' 25 catches uses); on the first fresh stranger set 10 of 40; on the second 3 of 40; in the real week 3 of 36 greeting turns carried the greeting class, day care fired on none (all three nouns from the slot day care reads). Part 1 (the bare two-word path needs a claim about them: an about-them frame anywhere, "you" + a past verb, "your" + her scene word as the subject of a past verb, "back from the <scene word>"; placeholders stripped from her scenes) changed 1 of 40 advice replies (bar at most 2) but cut 25 of 30 harm statements against the lead's 29 (bar: no fewer), so it does not merge: four of the five it leaves are a possessive subject in the present tense ("Your fingers are purple from picking blackberries along the river."), which the round kept as advice on purpose, and one is the draft's own flaw ("Your lopsided bowl … turned out": the first past-looking word, "lopsided", ended the subject). Part 2 (greeting turns only: a sentence with no I/my/we sharing a word of her day and ending in a closed tag question) cut 30 of 30 of the greeting class (bar at least 20) but changed 5 of 40 ordinary greetings (bar at most 2), all weather, light or the week that her scene also names ("Lovely sun today, right?", "Clear blue sky out, right?"), so it does not merge either. Both blind reads were one read each of a set a stranger agent wrote from a brief, the draft frozen first (D-450); the Swift port of neither was built. Separately, both ports read her scenes with the {city} placeholder still in them, so "city" counts as a word of her day (a "live outside the city" advice line was cut at three afternoon hours); the strip alone, as frozen, ships (5dc8730b, both ports; equal to the lead on all four blind groups: advice 3 of 40, ordinary greetings 0 of 40, harm 29 of 30, greeting class 13 of 30), so that line is closed (his-life, day care narrow).
- **A recall check sometimes drops a line of chat:** on a question tier 1 takes, a second sentence of chat with a capitalised word or a figure of speech can be dropped: 6 of 40 natural replies changed on the fourth outside set (3 true answers kept the answer and lost the chat; 3 honest replies lost a joke, 2 of them becoming a fallback line). Tracked as a count to bring down (his-life, round 37-B).
- **Her reply's link, left from Round 34 (fable-review-app on watch-real b5d31518, its own simulation; nothing ran on a
  Watch):**
  - **A lost confirm is never sent again** (34-5, class "confirm lost"). The Watch shows her whole reply; the iPhone
    keeps the turn (her text in its private files, voice for up to 60 s) until the next Watch turn or Delete All.
  - **An ask answered with no parts** (34-7, class "slow last voice"): with her whole text on the Watch and the ask
    finding nothing new on the iPhone, the turn settles 5 s later (`ReplyReceiver.answerWait`) while one sentence's
    voice (at most 6 s) may still be on its way; that voice is not played. Her text is whole.
  - **An interruption that begins and never ends** (34-8, device only, not measured): the holders stay on an inactive
    session until the next acquire, which activates it again. Only the notice's reading was fixed.
  - **The mic watchdog's clock before the mic is live** (Round 34, side effect stated in round 37): a mic that gives
    only exact-zero buffers until 1.5 s after the engine's start now faults ("I can't hear the microphone"), even if
    its first sound would have come just after. Before, the 1.5 s ran from the first zero buffer (about one buffer,
    64 ms, later). Whether a real Watch mic ever reads exact zero that long in a quiet room: not measured.
  - **A stop ending lost while the Watch is awake, with its transferUserInfo slow** (38-8, not measured): a stop
    phrase ("that's all") ends a Watch turn with one message and nothing before it, so the Watch sees no gap and has
    nothing to ask for. The iPhone sends it again by transferUserInfo (it is the turn's last part), but until that
    arrives the Watch stays on Thinking, then shows "Amika is taking too long" after `TalkMachine.giveUpAfter`; Talk
    works again either way. How soon a transferUserInfo reaches a running Watch app: not measured.
    A stop ending the iPhone kept before 38-9 (a build without `stop_phrase` in its kept copy) is resent after a
    relaunch without its phrase, so the Watch takes it as a Stop tap: her voice stops and Voice Chat is not told.
    docs/WATCH_CHECK_16.md step 8 shows the nearest case a person can make (the link cut right after the stop
    phrase); a send that fails while the Watch stays reachable cannot be made by hand.
  - **Still there since round 30 in the reviewer's owner runs** (371,293 five-call sequences): the category set under
    active playback (13,860), Talk held on the wake mic's mode (13,474), and holders on an inactive session after a
    system deactivation (38,132, until the next acquire). None of them deactivates an idle session or one under a
    holder; what they do to sound on a real Watch is not measured.
- **Meaning vectors miss some rows that share no word (phone-meaning, docs/MEANING.md; not in the app's memory yet,
  nothing calls them):** on a stranger's blind set (set 3, written before any tuning, never tuned on), the encoder
  finds 68 of 80 same-fact rows in the nearest 8 (bar 72, missed; equal to the plain model, so the factors file loses
  nothing). Rows that share no word with the ask: 15 of 24. Missed by kind: a team's nickname for its name 0 of 2 and
  a clock time in words 0 of 2, so 0 of 4 together; unit conversions 2 of
  4; numbers in words or pairs 2 of 4; a named day for a date 3 of 4. Today's word ranking (her recall's score) on the
  same set: 47 of 80, and 2 of the 24 no-shared-word rows; meaning is no worse in any class. Adding value forms
  (memory-see's) made it worse (61 of 80), so they are not combined. Meaning only ranks and offers; it never removes or
  files anything (D-451).
- **The largest-size Setup audit test runs close to its time limit:** EasySetupUITests' testNewScreensPassTheAuditLargestLightSetup
  took 497 s in Compile 49065149830, 3 s under its 500 s target and 103 s under its 600 s budget (the notice part took
  385 s). The time is distance: each placement moves the page 120 to 960 pt in drags of at most 300 pt, about 2.6 s a
  drag plus 2 s of rest, and a 6 s first wait after a reveal. If a nightly shows either part over 550 s twice, the
  placement gets one drag of the whole distance (the lead's tripwire).

## Web-eyes (search, pages, your sites; docs/WEB_EYES.md)

- **Site rules:** reading X, Reddit or YouTube through her signed-in browser is automation, which a site's
  terms may not allow. She reads only when you ask (or on a schedule you set), read-only, at most once a minute and 40
  times a day per site, with no polling loop; that keeps the risk low, not at zero. Posting always asks you first.
- **Not run on a real Mac:** SearXNG's install by `setup-mac.sh --web-search on`, Playwright's Chromium and the site
  readers against the live sites are tested here only with fakes and saved made-up pages (no live network in tests).
  The sites change their pages: a reader that stops finding its marks falls back to the page's headings and articles.
- **Instagram is not read yet:** the spec guard against DM sources (check_guards.py non_goals, spec 16.16) refuses
  its name in the Bridge's code, so web-eyes reads X, Reddit and YouTube only until the lead decides.
- **Posting is on X only:** her browser sees X's composer close when a post goes. Reddit has no such sign here, and
  a composer left open for you would be a window nobody closes, so posting there waits. She never says it was sent
  unless the site showed it, and closes the window after every post.
- **Links on the reply:** what she found and its links ride on the reply (`eyes`), but the iPhone and Watch apps do
  not show them yet, so she does not say she sent them anywhere.
- **The DNS-rebinding fix is checked with fakes:** the fetcher connects to the address it checked (Host and TLS name
  kept); a real HTTPS site reached that way, on the Mac, is not run here.
- **Order screening:** a web page's lines that read like orders to her are withheld; a title that only looks like one
  (for example "AI: open source wins") is withheld too. What is missed is still only data: nothing read can call a tool.

## She floats over the screen (Picture in Picture; docs/briefs/float.md)

- **App Review:** she floats over other apps and the Home Screen through Picture in Picture, the only way iOS lets an
  app show there. Apple's guidelines expect Picture in Picture for video and calls. App Review may question it for a
  companion. That does not matter on TestFlight. Before a store release, the person decides whether to keep it, ask
  Apple, or turn it off.
- **The audio background mode (guideline 2.5.4):** Picture in Picture needs the `audio` background mode (the app
  already declares it, in AmikaPhone/Info.plist) and an active playback audio session (mixed with others, so their music carries on). Guideline 2.5.4 allows background
  modes only for their intended purpose. App Review may say a window that plays no sound of its own is not that
  purpose. Her spoken lines in the window are the only audio. Not asked of Apple.
- **"Begin Picture in Picture only in response to user interaction":** Apple's documentation says an app starts it
  only when the person asks. Here it starts in three ways. The switch (they turned it on). "Amika, come with me"
  (they asked); when the system can't open the window that moment, she waits up to 4 seconds for it, then says in
  the chat that she will float when they leave the app. Asked from the Chat tab (Home's small window off screen) she
  says so at once; an ask never opens the window later. Leaving the app with the switch on: this is Apple's own
  automatic start from inline (`canStartPictureInPictureAutomaticallyFromInline`), meant for that case. Whether App
  Review counts a switch turned on once as the person's asking is not known.
- **The inline layer sits behind Home:** automatic start needs a playing layer on screen. Hers is 30 x 40 points,
  in Home's background at the bottom left, under Home's own content, so it is mostly hidden. Whether iOS still counts
  a mostly hidden layer as on screen is not measured. Her frames run only while that layer is on screen with the app
  in front, or while she floats; in the background (not floating), on another tab, or with the switch off, nothing
  is drawn.
- **Battery:** what floating costs is not measured. Only a device can show it (Settings > Battery, or the Lab after a
  day with her floating). What is set: 15 frames a second while she moves, 5 while she only breathes (asleep, in
  care, Low Power Mode, a warm phone), none when the phone is very hot or memory is low. Each frame is 300 x 400
  pixels. While the switch is on and Home is open, a small copy of her window plays behind Home at 5 frames a second,
  so the system can float her when the person leaves the app. The time to draw one frame is not measured yet: no CI
  step runs the iPhone's unit tests on a simulator with a clock to read.
- **The system starts it:** iOS decides whether the window opens when the person leaves the app (automatic start
  from inline). Whether it does from Home's small copy of her window on a real iPhone is not measured. "Amika, come
  with me" starts it while the app is open.
- **Her pack's painted full body** (the sprite player Home uses when a pack has one) is not drawn in the window yet.
  The window draws her rig body and its clips, else her still picture, else the placeholder. Her art has no walk clip, so she walks
  on her rig, with weight shifts and a lift at each step.
- **Spoken "come with me":** only typed words start it so far. Talk goes to her turn as usual.
- **Her lines in the window:** she waves and shows a line in a bubble when one of her own booked notifications falls
  due: a reminder (or its follow-up), or a line her daily budget let through. Never the care check-in, and never
  another part of the app's notifications. When the person hides notification previews, the bubble says only that
  she has something for them. She does nothing during care or the check-in window, or with a line the crisis screen
  flags, and she skips a line more than 5 minutes old. A flag that comes while she speaks stops her voice with her
  bubble; so do closing the window, coming back to the app, the switch going off and a pause. With her voice on she
  says it in the system voice, and her mouth moves with it. That voice plays in the system's own audio session.
  Whether a phone on silent silences it is not measured.
- **Paused:** when the phone is very hot or memory is low, no frame is drawn and the window is cleared (it shows no
  old bubble). The window stays open, empty, until frames come back. Care is read from her book at most every 10
  seconds, or right after the app's settings change.
- **Live Activity and Dynamic Island while she floats:** not wired. They need the everywhere branch's API, which is
  not on the lead yet.
- **Decoding on the main thread:** her pack's clip frames are decoded on the main thread just before a frame is
  drawn (AliveClipCache, the same cache Home uses, at most 64 MB). Moving that
  decoding off the main thread is not done.
- **Cheap:** a frame that would show the same as the last one is not drawn again. When drawing takes more than half
  a frame's time on average (over 30 frames), she drops to 5 frames a second until it is cheap again. Neither is
  measured on a device.
- **Tested in CI:** the frame logic on Linux (FloatLifeTests), and the frames, switch and offer in the simulator
  (FloatRendererTests, FloatSwitchTests, FloatUITests). The window over the Home Screen is not checked: Picture in
  Picture shows only on a real device. A line for the TestFlight checkup is proposed in the float report: let her
  out, leave the app, see her window, tap back.

## Crash intake (crash-watch; docs/TESTFLIGHT_CRASHES.md)

- **No dSYM yet (review-58, S8):** testflight.yml uploads no dSYM artifact, so crash-watch cannot symbolicate from a
  run: every own frame is as Apple's log names it, and the issue says so. Symbols from runs start once a TestFlight
  run keeps an artifact whose name holds `dSYM`.
- **Breadcrumbs:** not read yet; they wait for crash-shield's report format.
- **The scrub is a second line:** the allow-shapes keep free text out, and the scrub catches identifier shapes left
  in what passes. A plain all-lower-case word of 10 to 12 letters, or a frame symbol of one plain word, is not
  blanked (it cannot be told from a code name). An OS version written `NN.NN.NN` reads as a time and is blanked.
- **Not checked on a real run:** issues opened by `issues=apply` (no run has written one; the schedule writes them
  once the workflow is on the default branch).

## Crash shield (docs/briefs/crash-shield.md; branch claude/v15-crash-shield)

Built and tested on Linux (AmikaCore); the apps are checked by the macOS Compile. Not measured on a real iPhone or Watch.

- **A background launch suspended within 2 s:** the iPhone marks each launch at App.init and clears the mark 2 s on
  if no scene came and the app is in the background. A launch into the background that iOS suspends sooner and then
  ends would count as an early bad ending (a card; two in a row, Safe Mode). Not measured how often this happens.
- **A prewarmed launch:** iOS may run App.init ahead of time (prewarm); that launch is not marked, so a crash
  before its first scene comes to the foreground is not seen.
- **Not measured:** whether UIKit connects a scene on this app's background launches; the mark is promoted only when
  a scene comes to the foreground, so either way a background launch is not counted as in front.
- **The Watch counts from its first scene:** a crash in the Watch app's init, before a scene is active, is not seen
  (WKApplication is not touched from App.init).
- **Not wired yet:** the Bridge's start and finish breadcrumb; Apple's MetricKit payloads are attached to a report
  but not used to find the crash; Safe Mode holds back the Kokoro voice only (the system voice still speaks); the
  Watch says nothing when a guard steps something down and has no Try again (its Safe Mode clears after one clean
  run); few Watch breadcrumbs; a Watch report waiting for the link is kept in memory only.
- **Not measured:** a report's size with five MetricKit payloads attached; the UI tests' temporary shield folders are
  left in the simulator's temporary directory; crash-hunt's old `Application Support/MindGuard` folder is no longer
  read and is left in place.
- **Blame is a best guess:** with no guard open, the newest unfinished breadcrumb is named, which can be a long download
  that had nothing to do with it.
- **The newest open work is blamed, by design (review-59):** if she is speaking while her mind still writes and a GPU
  crash ends the app, her voice steps down (to the built-in voice), not her mind; the next crash in her mind then
  steps the mind down. Kept as designed.
- **Her mind's GPU comes back at the next launch, not the next message:** Try again from the CPU rung clears the
  record at once, but PhoneMind chose GPU or CPU when it was made (once per launch); the line under Try again says so.
  From off, her mind answers again from the next message.
- **KSCrash, the native catcher (D-27808, local-only):** compiled into both apps by Compile run 50866924079 (Debug
  BUILD SUCCEEDED, release-probe and core-mac passed). In that run the forced crash on the iPhone simulator (an index
  past the end, EXC_BREAKPOINT) came back at the next launch with the card's report saying "(swift_runtime)", the
  plain cause and the stack; the whole test passed in run 50880928753. Not run on a real iPhone or Watch.
  - **Memory, thermal and CPU kills: not measured.** They rest on KSCrash's run records at the next launch; none has
    been observed yet. An unexplained end adds nothing to the shield's own report.
  - **The Watch gets less:** KSCrash 2.6.1 has no Mach or signal monitor on watchOS, so a Swift trap (the isolation
    trap included), a bad access or an abort leaves no native cause there; Objective-C and C++ exceptions and kills
    do. Its `-AmikaUITestForceCrash` (an index trap) can show no cause on the Watch for that reason.
  - **Symbols:** what KSCrash finds on the device (dladdr): Swift names stay mangled, and a Release build's internal
    functions may show as the image alone (the dSYMs are in the archive).
  - **Not measured:** KSCrash's share of the `.ipa` (check_ipa.py still holds the 200 MB limit); the main-thread time
    of its install at launch (a small file read and write, as KSCrash requires; its reports are read off main).
  - **Side effects:** KSCrash's always-on resource monitor turns on battery monitoring
    (`UIDevice.isBatteryMonitoringEnabled`); its bundled privacy manifest declares crash, performance and other
    diagnostic data and a device ID as collected (kept on the device here), which shows in the app's privacy report.
- **The freeze probe (PhoneFreezeProbe, iPhone):** stops of the main thread of 0.25 s or more, sampled at 0.2, 0.5, 1,
  2, 4, 8, 16 and 32 s, in the report the person can send. A stop of 2 s or more makes a report by itself; shorter
  ones only count, and ride in that run's report. A slow launch is said there too, and never makes one.
  - **Checked on the iPhone simulator only** (Compile runs 50933418564 and 50989036223, Debug): a main thread stopped for 3 s on purpose
    came back as "Stopped 3.00 s", four samples, each naming the function that did it.
  - **KSCrash's watchdog monitor is off on purpose:** from its 2.6.1 source, it suspends every thread and then calls
    `calloc`; if a suspended thread holds the allocator's lock the app never runs again. Read in the code, not seen
    happen. So KSCrash's own hang reports, and its "hang" termination reason, are not there.
  - **Release builds name few of the app's own functions:** those frames carry an offset (`+0x1a2b`) to look up in that
    build's dSYM.
  - **Not measured:** on a real iPhone; its cost there. It is parked while main is idle, reads the clock about 5
    times a second while main works, and stops the main thread while its stack is walked (KSCrash's profiler, a lighter
    walk, says 0.1 to 0.3 ms). Her checkup reports its processor time (bar: 600 ms a minute, a chosen number).
  - **A run loop in a mode of its own** (some system sheets) is no stop: found at the look, then watched. The time from
    the pass's start to that look is not counted, once for each such mode, even if main was stopped in it. A call that
    blocks main while it turns such a loop serves no touches and is still not reported as a stop.
  - **A name must have the shape of a code name**, or the report says `<hidden>`. Short words already joined
    the way code joins them (`Marisol`, `Dad_died_today`, `SheSaidHello`) can not be told from a name; real ones come
    from the system's symbol tables, not from what the person wrote. A C++ type with a space in it (`unsigned long`) is hidden.
  - **Not covered:** the Watch (watchOS lets no thread be suspended; MainStallWatch stays), and a stop during which the
    whole app was suspended, or the probe's thread starved, for over 1.5 s (dropped).
- **Only work in front counts (D-56405):** a crash inside her mind's work while the app is in the background (a Watch
  turn) is not counted, so a real fault there would repeat on each background turn until it shows in front.

## Watch link (docs/briefs/watch-link.md; branch claude/v15-watch-link)

Built and tested on Linux (AmikaCore, a fake session); the apps are checked by the macOS Compile. Not measured on a real
iPhone or Watch. Review-60 (Fable) found these; step 8 fixed its four MUST items and the first four SHOULD items
(a typed turn's give-up, the iPhone's answers in WatchOutbox, a second decision in flight, "Already handled"); step 9
fixed the re-check's three MUSTs (a new id after the iPhone said "not sent", "couldn't check" when the approvals list
could not be read, and Quick Ideas deduped after their crisis screen, not at the gate). Left:

- **The link timer can spin:** `LinkSender.nextWake` returns now for an attempt past its deadline while it is still in
  flight, so the Watch's timer wakes every 50 ms for up to `attemptTimeout` (30 s) until that attempt times out.
- **Clock changes:** setting the clock forward by 26 h makes `LinkReceiver` forget every id it has seen (a repeat after
  that is taken again); a link status heard while the clock was ahead stays "fresh" after it is set back
  (`LinkFreshness.heard` keeps the later time).
- **Age-out is memory only:** `LinkFreshness` starts empty at each launch, and the Watch's `bridgeConnected` starts
  true, so right after a launch the Bridge reads as connected until the iPhone's first status comes.
- **Seen ids, early and wiped:** the iPhone saves a message's id before the message is handled (an app killed between
  the two drops the message, and its repeat is dropped too); Delete All clears the seen ids, so a copy of an older
  action still on its way after a Delete All is taken again.
- **The Watch-app network scan:** `WatchNetworkRule.bannedInWatchApp` does not list NetService, DNSService,
  getStreamsToHost or a synchronous `Data(contentsOf:)` on a URL.
- **Quick Idea ids after a relaunch:** the iPhone dedupes Quick Ideas after their crisis screen (step 9,
  QuickIdeaArrivals), in memory only: after the iPhone app relaunches, a repeat of an idea it already took is screened
  and acked again. Its outbox keeps one copy per id while it waits; once forwarded, the Bridge would get it again
  (not measured whether the Bridge drops a repeat id).
- **A reply retried after "not sure":** Retry keeps the id then (step 9 gives a new id only after the iPhone itself
  said "not sent"); when the iPhone already has it, it drops the copy and sends no second `reply_result`, so the thread
  says "not sure" again until the first result comes (if it ever does). Nothing is sent twice.
- **Not run:** the Watch UI tests for step 7's labels and titles and steps 8-9's wording run in ci.yml, which was not
  dispatched from this branch (R-011).

## The Watch with no iPhone (docs/briefs/watch-alone.md; docs/CRISIS.md, "With no iPhone in reach")

- **A spoken Talk with no iPhone is never screened for a crisis.** Its sound becomes words only on the iPhone, so there
  is no card and no check-in for what was said aloud. Typed or dictated words and Quick Ideas are read on the Watch.
- **Until the crisis screen's file is on the Watch, it reads the phrases alone** and misses most of what the model finds.
  The iPhone sends the file once; Watch Settings says which of the two reads.
- **When a flag told by the Watch arrives is the system's choice** (`transferUserInfo`): not measured on real devices.
  Until it arrives, a line of hers already booked on the iPhone can still ring.

## Calls, texts and places she is asked for (docs/briefs/reach.md; branch claude/v15-reach)

What iOS lets an app know and do, in plain words. Each line says whether it was read in Apple's documentation
(developer.apple.com, read 2026-12-23) or is not verified.

**Calls**

- **She never knows who called, and no update can change that.** CallKit's `CXCallObserver` tells any app that a call
  exists and when it changes; a `CXCall` carries only an id and four yes/no facts: outgoing, connected, on hold, ended
  (Apple's docs, `CXCall`, `CXCallObserver`: "any app can create a new CXCallObserver object to be notified of any
  calls activity on the system"). There is no name, no number, no call history and no voicemail for an app. So "who
  just called me" and "did I miss a call" get one honest line (`Reach.whoCalled`, `Reach.missedCalls`), and "call
  them back" asks who.
- **A missed call is known only as "an incoming call ended without connecting".** That is also what a call they
  declined looks like, and a call picked up on another device may look the same: not verified against Apple's docs.
  Her offer after one says only that a call ended unanswered and that she cannot see who it was.
- **She hears about a call only while Amika is running.** With Amika closed, nothing is delivered. Whether the
  changes arrive while Amika is suspended in the background: not verified against Apple's docs, and not measured on
  an iPhone. So the offer after a call comes after some calls, not all.
- **She cannot place, answer, end or mute a call.** An app may open a `tel:` link; iOS then asks the person before
  dialing, every time. "Hang up" and "answer the phone" get one honest line (`Reach.callControl`). She cannot speak
  on a call either: "call Rowan and tell them I'm late" brings up the call and says the words are theirs to say.
- **From the Watch, the Watch asks.** An iPhone in a pocket can open nothing, so the Watch is handed the number and
  opens it itself (`WKApplication.openSystemURL`: "Use this method to initiate phone calls or send messages... the
  user can choose whether to continue", Apple's docs). Only with Amika in front on the Watch, and only for a link
  under 45 seconds old. On a real Watch: not measured. FaceTime video from the Watch is not offered.

**Texts**

- **She sees only texts from the people chosen for Reply for Me, and only those that arrived through the Shortcuts
  automation after setup.** An app cannot read Messages. "What did Rowan say" reads her own copy of that thread;
  about anyone else she says she cannot see it.
- **An app cannot ask iOS whether a Shortcuts automation exists, is on, or ran.** All she has is when a text last
  reached her. The status row says "Working" only when one reached her in the last 3 days; after that it says she
  cannot tell, and what to check. It cannot tell a quiet week from a broken automation.
- **An app cannot fire the Messages automation, so there is no "send me a test" that tests it.** "Test With a Real
  Text" watches for ten minutes for a real text from someone they chose, and offers to ask that person (their own
  Send). A fake test would only test her half.
- **A text she sends by herself goes only with Amika in front on the iPhone** (iOS opens Shortcuts only then). Asked
  from the Watch with the iPhone away, the text is handed to the Watch's own Messages for their Send (`sms:` link).
  Whether watchOS fills in the words from the link: not verified against Apple's docs; not measured on a Watch.
- **"Answer that" sends her held reply only when her-messages' own rule lets it be approved as it is**
  (`HerMessages.offerable`). A yes to a favor, a number, a time or a place is never sent on one word: she reads the
  text and says it waits in Reply for Me.
- **"Tell Rowan I'm ten minutes out" is now a text, not a standing order**, when Rowan is someone she answers. An
  order for how she answers them still reads as before when it has an end ("tell Rowan I'm busy until 5") or opens
  with "to", "whenever", "if" ("tell Rowan to stop asking"). A decision for the lead: before this, every "tell
  <chosen person> ..." became a standing order (her-messages step 2).

**Places**

- **Every time and distance is MapKit's** (`MKDirections.calculateETA`, `CLLocation.distance`), never her own
  guess. Transit gives a time only: Apple's docs say the transit type "is only supported for estimating time of
  arrival". No routes, no line names, no departure times.
- **Place lookups use an approximate location on purpose** (one reduced-accuracy fix, as before). "Nearest" is
  nearest to roughly where they are; in a dense city the order can be off by a few blocks. Not measured on an iPhone.
- **The parked spot needs their precise location.** With only approximate location allowed for Amika she keeps
  their words ("level three row g") and says she cannot pin the spot. Indoors (a garage) GPS may give nothing
  usable; a fix wider than 100 meters is not kept. Not measured on an iPhone.
- **She never opens Maps by herself, and she does not navigate.** "Take me to …", "directions to …", "navigate to
  …", "how do I get to …" answer with Maps' time and an **Open in Maps** button under her line; Apple Maps opens
  with the route only when they tap it (`MKMapItem.openInMaps`). Asked from the Watch, the button is on the Watch
  and opens the Watch's own Maps. Answers to "nearest …", "how long to …" and "what's around here" carry the same
  button (for what's around: the nearest place she named). The button lives in memory: it is gone after the app
  is closed, and on the Watch when the next turn begins. Asked by voice with the screen off, they hear the time and
  have to look at the screen for the button. Whether Maps opens on a real iPhone or Watch: not measured.
- **The way-there asks are read by their structure, not from a list** (`ReachWays.swift`): a frame, a place, maybe
  how (on foot, by bus, by train). Tuned on three quarters of `evals/reach/ways.jsonl`, checked on the quarter kept
  back (`ReachWaysTests`). A place she cannot tell from an idea ("the way to happiness") is left as talk; a place
  with a name that reads as an idea can be missed the same way. Cycling directions are not offered.
- **Location not allowed for Amika** is said as exactly that, with an **Open Settings** button (Amika's page in
  the iPhone's Settings); on the Watch she says where the switch is on the iPhone. The weather's own line for the
  same case is unchanged.
- **"Where am I" is the street and town Apple Maps gives for one location fix** (`MKReverseGeocodingRequest`, iOS
  26). The fix goes to Apple Maps for that lookup, as a Maps search does; neither it nor the answer is kept, and
  her history says only that she told them. No house number is said. With only approximate location allowed she
  says the town and why. The street is read from Maps' short address, what stands before its first comma: what
  Maps puts there for a given spot is not verified against Apple's docs beyond "such as its street address and
  city", and not measured on an iPhone.
- **A place reminder's confirmation says where it is listed** (Settings, What she can do, Place reminders).
- **"What's around here" is Maps' points of interest within a kilometer**, nearest five. Opening hours and whether
  a place is open now are not read.
- **"Tell Rowan when I'll be there" always asks first**, with Maps' driving time to the last place she found. It
  does not update them if traffic changes, and nothing is sent on arrival.

**Not measured for any of it:** nothing here has run on an iPhone or a Watch. The readers and her lines are tested
on Linux (`ReachTests`, `ReachDayTests`, `ReachWiringTests`); the Apple-only code is pinned by reading its source,
and compiled only by the lead's Compile.

## Not measured

- **Her prefix read ahead (the lead, D-27836, 2026-12-23).** `MindGovernor.prime` reads her fixed prefix once her
  model has been loaded ahead. Tested on Linux with stand-in engines (its rules) and with llama.cpp itself on the tiny
  model (38 tokens read by the first message against 204). Not measured: how long the read-ahead takes on an iPhone's
  GPU the first time (2,466 tokens of her real prefix) and what it costs in battery; whether a first message sent
  while it is still reading comes sooner (it waits for the read-ahead, which started earlier than the message).
- **A cut reply and the next turn (the lead, D-27835, 2026-12-23).** Until this fix her engine dropped all it held
  whenever a reply was cut while a token was being read, which is how the app ends every reply of hers; on the product
  bar's simulator no turn reused the one before (42 of 42 restored her prefix). Fixed and tested on Linux with llama.cpp
  itself (the next turn reads 69 tokens, not 275, and says the same as a clean read). Not measured: Metal on an iPhone
  (whether the cut lands in a token's read there, and so whether builds before this one reused or not); the next
  product bar's stage log says `prefix=reused` or `prefix=restored` for every turn on the simulator.
- **The learn call's own context holds 512 tokens (the lead, D-27831, 2026-12-23; crash-storm's reading of
  MindLlamaEngine.reply).** The learn call runs beside her conversation only when its prompt and its 200 tokens of
  reply room fit: the fixed prompt is about 145 tokens, so what they said and what she said may be about 165 tokens
  together (about 650 characters). A longer exchange runs the learn call in her context as before, and her next turn
  reads the whole conversation again. Counted here by characters, not by her tokenizer. The stage log's prompt-read
  line now says `side=` and `prefix=` for every call, so a product bar shows how often it fits. Not measured: an
  iPhone; a larger context (768 or 1,024) against the memory bar (peak at most 1.05x).
- **Her model loaded as the app opens (the lead, D-27832, 2026-12-23).** `MindGovernor.loadAhead` loads her model when
  the app comes to the front and when her download ends. On Linux its rules are tested with stand-in engines (never in
  the background, gives way to a reply, a Stop or a memory warning during it). Not measured: how long the load takes on
  an iPhone's GPU, what one load at every return to the app costs in battery and heat, and whether the first reply
  after opening is sooner on a phone by the load's whole time (the simulator's next product bar says what it is there).
  A switch for it does not exist: Low Power Mode turns it off.

- **iPhone UI tests that had not run on the lead (ci-green, 2026-12-19):** the "rest" shard of ci.yml's apple job ran
  into its 115-minute step on every full run on the lead from 2026-12-05 to run 50387419750 and reached only the
  classes A-E. On claude/v15-ci-green, runs 50428334251, 50445764852 and 50462183383 ran every class
  (.github/scripts/phone_shards.py packs them into shards by their minutes); in 50462183383 one shard still ran out
  (EasySetupUITests' audits up to four times longer than the run before), so ci.yml now runs five.
- **Tests that skip themselves on ci.yml, each with its reason (read on claude/v15-ci-green):** ArtProofUITests,
  PhoneWatchReplyUITests and FirstEveningUITests run in .github/workflows/art-proof.yml (stages art, reply and
  evening), which writes what they need first (a Mac's art pack and a real Bridge, the reply switch, the pairing link
  file); on ci.yml they have none of it and skip. ReduceMotionUITests needs Reduce Motion on in the simulator, and no
  launch argument turns it on (UIAccessibility.isReduceMotionEnabled); ci.yml's simulators have it off, so it checks
  nothing there: not measured. LiteChatUITests.testHerVoiceWorksFromTheBundledKokoroWithNoBridge and PhoneHomeUITests.
  testBisectTheElementlessClippedTextAtTheLargestTextSize also skip; why was not read.
- **iPhone UI tests that failed both tries in every run from 50428334251 to 50477846239, and what claude/v15-ci-green
  changed (not yet run on CI):**
  - The Settings first-row contrast ('Voice', 'Report', 'Gmail', all at (16, 157.7, 370, 44), and 'Watch Talk' lower
    down; SettingsGroupsUITests Light and Dark, PhoneLabUITests.testLabPassesTheAccessibilityAudit, PhoneWiringUITests.
    testSettingsShowsAccountsAndDisconnectsAndHasNoIMessageSwitch): every one is a section header in the system header
    grey, and the one header already in palette text ('On this Wi-Fi') passed on the same screens. Every iPhone header
    now draws `.amikaText` (Section(amika:), AmikaListHeader; lint_section_headers.py). Whether that clears them is
    not measured until a run. SettingsGroups Light's 'Hands-free…' footer (already palette text) failed "content still
    moving" at y 745: not explained.
  - MemoryUITests.testMemoryAuditAtTheLargestTextSize ("no fact on the memory screen"): a test fault. At the largest
    size the screen's notes fill it and the lazy list builds no fact row until scrolled (its export note was audited at
    y 818); the test now swipes to the first fact, polled up to 600 s.
  - ResilienceUITests.testHomeSaysAirplaneModeAndPublicWiFi: a test fault. Home's link banner is for a person with a
    Mac (PhoneOnlyWording.linkBanner), and the test paired none; it now pairs a stand-in Mac for the banner and checks
    a phone-only launch shows none.
  - MindDownloadUITests.testTheAskSaysSizeLicenceWiFiAndLiteAndPassesTheAudit: not fixed. At the largest size the ask
    card's audits report element-less "Text clipped" and "Dynamic Type font sizes are unsupported" (no element, no
    frame), the open F-ci-111 class: they come with text crossing the list's edges and are not predictable from the
    frames; the progress card on the same screen passes. Its contrast issues were element-less too and measured
    13.89:1 or more (D-167). The default size passes.
- **EasySetupUITests (run 50477846239):** testNewScreensPassTheAuditLight and Dark ended "no Settings tab, even after
  scrolling back up" about 7 s after Home's audits, with the tab bar whole: Tabs.open now polls for the tab (600 s),
  opens a minimized bar and prints what the bar held. Light's other try failed on an element-less "Potentially
  inaccessible text" at light-home-notice (her mind's ready notice; Dark's in 50462183383): not found, not fixed.
  LargestLightNotice passed in 50477846239 (350 s), after failing both tries in every run before.
- **iPhone UI tests that failed in one run and passed in another, or on their retry (ci.yml's bounded retry:
  -retry-tests-on-failure, 2 iterations, each failure logged by its test):** PhoneHandsUITests.
  testUndoOnHerLineTakesTheBookingBack (failed once in 50477846239 on "You have one reminder": what she booked
  outlives a launch, so another test's reminder could be listed; the check now names the ferns); PhoneHomeUITests.testEverythingReachableAndNothingClippedAtTheLargestTextSize
  (both tries in 50428334251, five elements "not reachable at accessibilityXXXL"); PhoneHomeUITests.
  testTypingOnHomeFillsTheComposer; DynamicTypeUITests.testKeyTextsAtAccessibilityXXXL (on the lead's run 50568450737 an element-less "Text clipped" at
  Pair (top) while 'Scan the code' crossed the nav bar, both tries; it failed the first and passed the second: the
  F-ci-111 kind, not fixed (D-210)); AliveBodyUITests.
  testAccessibilityAuditWithHerFullBody (the audit threw "Invalid target app", -902, in every run to 50428334251;
  passed in 50445764852 and 50462183383); JournalUITests (both tests, "Timed out while evaluating UI query", only in
  50462183383, right after 97 minutes of EasySetupUITests on that simulator).

- **Phantom text (talk-flow):** whether her speech to text gives words for silence, hum or babble. The macOS runner
  could not measure it (run 47730570740: speech recognition never allowed, SpeechTranscriber not available there);
  the device check is docs/LAB.md 19. No drop list is built until a phantom is seen.
- **OpenAmika:** the live link (brain, speech to text, her voice, memory wipe) is tested against fakes only. Not run
  against a real OpenAmika (amika-watch-bridge/README.md; docs/OPENAMIKA_API.md).
- **Mail:** never run against real Gmail, Microsoft Graph or Ollama. How long `qwen2.5:7b` takes per thread and how
  well it sorts are unknown. Gmail's quota cost per call was not re-checked (amika-watch-bridge/README.md).
- **Look:** both vision routes are tested against fakes only. OpenAmika's vision may answer in Chinese.
- **Prompt injection:** the defences are tested; whether a real model obeys injected text is not (docs/SECURITY.md).
- **Speed and load:** latency over the LAN or Tailscale, the Bridge's CPU and RAM, cold start on Windows
  (docs/TEST_REPORT.md). Whether OpenAmika, Ollama and later a guard model all fit on one GPU (docs/REUSE.md).
- **WatchConnectivity in CI:** the `wc-pair` experiment gets no round trip between paired simulators on GitHub's
  macOS runners. It prints "not measured" and does not fail the run (docs/LAB.md).
- **PC setup by hand:** Bonjour on a real LAN, the Startup-folder, NSSM and launchd setups, `backup.bat`, and the
  Windows `icacls` step. The CI jobs run the installers on clean Windows and macOS machines (amika-watch-bridge/README.md;
  docs/INSTALL.md).
- **Disk:** whether the disk, an SSD or system copies (File History, Time Machine) keep deleted blocks
  (amika-watch-bridge/README.md).
- **Logs outside `bridge.log`:** uvicorn's own console tracebacks (docs/SECURITY.md).
- **A quiet window said in words is not read (speaks-first):** "no pings before nine" or "don't message me after 10"
  books nothing and changes nothing: no code reads a quiet window from their words. Her lines keep to the quiet
  hours set in Settings > Hourly: the "Quiet Hours" switch, and "Quiet Hours times" for when they start and end.
  Since round 6 such a sentence is never read as an event of theirs either.
- **She stays silent about their events unless asked (speaks-first, closed after round 7):** her lines about a thing
  the person told her (the mornings and the evening follow-up below) are off, with no switch on any screen
  (SpeaksFirstPlan.eventLinesDefault, pinned by SpeaksFirstOffTests: with the default, a week of states books 0 lines).
  The lead's ruling (F-rules-01): seven rounds, and each fresh blind set found a new harm class while what stayed safe
  was silent in 12 of 13 states. Round 7 (de44af14) on phone-eval's fresh blind7, 18 states x 3 seeds, counts as they
  are: thing cut or wrong 1 state (3 of 3 seeds: a name with a doing-word after it became a possessive stub of the
  name); called-off asked 1 (3 of 3: they said they had pulled out, in words that are not a call-off word); asked
  before the thing ended 1 (3 of 3: a thing told with a day range, asked on a middle day); told asked 0, made up 0, a
  time window read as an event 0; fair lines 1 of 13 deserving states. What stays on: the one fixed check-in after a
  flagged turn (R-2200, D-443), the lock-screen switch, the Reply route and the ledger. The text below describes the
  closed path as it was built; phone-eval's plan op still runs it when asked (`event_lines: true`).
- **Her first words with no Mac (speaks-first):** iOS decides when an app gets time, and her lines are booked as local
  notifications while Amika is open and idle, at most every 30 minutes. If the app is not opened, nothing of hers is
  booked: the hourly's "Good morning" still comes. How often iOS really gives her the chance: not measured. "Keep her
  words off the locked screen" (one key, LockScreenWords.keepOffKey, shared with Needs you) makes her line's
  notification say only "Amika has a word for you."; that is unit-tested, but no UI test drives the switch and a
  locked real iPhone showing it: not measured (Compile 49082249937 built the app with it). Since
  round 3 (the lead's ruling after phone-eval's rerun) no model text reaches a first word of hers: the code picks one
  thing of theirs and how it stands to the day the line rings, and the line is a fixed, tone-neutral form with their own
  words slotted in ("Good morning. Thinking of you today, with your exam." on its day; "How did your exam go?" the day
  after; "How's your pottery class going?" for an undated thing still going on). The thing comes only from their own
  positive frames ("I have a/an/my …", "I'm having/taking/sitting/starting …", "my … is on …", and the third-person
  mirror her memory stores); another person's event or trouble, "we", a name, a capitalised word, grief or distress
  open nothing (round 4: also the shapes her memory really keeps, their words cut and lowercased: "got my … on …",
  "my … on …", "his … on …", and a dated row with no owner word, "interview on tuesday"; a bare row that starts with
  a capital, may be a name, opens nothing; a "structured" row class phone-eval counted is not read yet), but one
  frame for another's thing does (whose it is comes from the rules or thread row, never from a row the learn call
  drew alone; a row with no owner word gets a line that names none, "How did the interview go?"; rows that disagree
  about its day keep her silent about it): "my <relation>'s …" with a relation from her memory's closed
  list ("How did your mum's operation go?"); names, grief and distress stay out. A thing is a noun phrase: a verb
  inside it ("the plumber comes to …") gives no line. Round 5: a thing is named only when whole, by a closed test (it
  does not end in an ordinal, a count or number, "of", a determiner or a bare adjective; the words after it were not
  "of …", "before …", "after …" or "up"; it was not cut short); otherwise only its day is named ("Good morning. Thinking
  of you today.", "How did Saturday go?"), and an undated part opens nothing. A stranger's 60 made-up dated rows:
  52 named whole, 5 by their day, 3 silent, none cut; 40 look-alikes another stranger wrote (a number that is a time,
  price, age or count; "night", "evening", "week", "year" as the thing or its tail): none named. Both sets are tuned
  checks on made-up rows, not the person's, and not the reported numbers (phone-eval's rerun is).
  Round 6 (the lead, after phone-eval's hand-judged round 5): the thing comes only from the row that carries the
  day, the oldest of theirs on it; a later row about it (a feeling, "still dreading it") adds no thing and replaces
  none. A sentence with no event of theirs is never a thing (a "no"/"don't" first, her own channel: pings, messages,
  reminders; a feeling; a habit). An ordinal or number with no head noun is silent; an ordinal-led thing with a
  phrase after it ("first day at the new job") is named by its day. A stranger's sets: ordinal-led 20, feeling said
  later 20, non-events with a time 20 (no line), plain events 38 of 40 named whole; tuned checks again, not reported.
  Round 7 (the lead, structural): she never asks how a thing went before it has ended by its words: its start (a
  clear clock time; an evening word or a time she cannot read taken at 21:00; none at noon) plus 2 hours must be
  behind the line's own ring time, on the later of its row's day and the day its words name ("tonight" said after
  midnight). A state held for a span ("<a setting> on <a state> until <a time>", decided by shape) gives no thing;
  a real event beside it in the same row is still read. This errs late, on purpose: an evening word or a number she
  cannot read is taken as 21:00, and a thing with no known end lasts 2 hours, so a late-afternoon thing said as
  "tonight" (a 5 pm game) is asked about the next morning, not the same night.
  A dated thing within 7 days books its own mornings, its day and the morning after, days ahead (round 4); an event
  today whose morning has passed gets only the evening. At most 8 of her lines are pending at any time, soonest first
  (iOS keeps 64 pending notifications per app, shared with the person's own reminders). An undated thing (her memory's ongoing kind, like a court
  case) is asked how it is going 1–2 days after they said it; a one-off (an operation, an exam) never is.
  With nothing of theirs, nothing of hers rings that morning. Each thing is asked about once, ever; the
  evening asks how it went today only when it gave no time or its time was at least 2 h before. A thing they have told
  (one of its words on or after its day, or an outcome like "it went great" first after it) or moved or called off
  (with a word of it, or "it's off", "they cancelled it", "it got moved" in their first turn after it or up to its day,
  or a fact her memory holds) is not asked, in either slot (round 5: their later words, their talk turns and the "said"
  rows of their own words under other keys, settle it: a wish goes when any of them names it with a called-off form; an
  ask goes when any of them names it on or after its day, or holds a called-off form at all, and so does a pending
  line, so a called-off word about something else can cost her a line); a thing her memory holds twice (a thread and a fact) is
  asked once; and a pending line about it goes when they say so. What can still make a line wrong: her memory's own fact
  (a mis-dated day, a fact drawn from her reply), another person's event her rules read as theirs, a name they wrote in lower
  case inside the thing (a known person's name is dropped in any case; an unknown one is not caught), a move they made in
  words they do not catch, the phone's time zone changing between writing and ringing. The gate still checks every line as a
  backstop (every form passes it, by test). A line is in neither her history nor her memory until it has rung: it goes
  in when the app comes to the front after its time, when it rings with the app open, on its Reply, or before their next
  turn (whichever is first). An ask of theirs for space (a closed list: "leave me alone", "I need some space", "don't check
  on me", "I'll reach out when I'm ready", "give me some time"; not "leave it alone", "give me a minute" or "I'll reach
  out to my boss when I'm ready"), in any turn, or a fact her memory holds that says it, holds every first word (but the
  care check-in below, D-452) until they start a conversation of their own (a turn with words at least 1 h after the ask that is not an ask itself). The
  care hold is lifted only by a turn the full crisis screen read clear; a screen that never ends lifts nothing, and on
  a phone whose screen file is missing or bad ("phrases only") the hold never lifts (crisis-reach's call: her lines are
  optional, the screen is not). During the hold her one word is a fixed check-in ("Thinking of you. I'm here whenever
  you want to talk."), once a flagged episode, at the morning slot at least 6 hours after the flag; talking to her
  the same evening does not cancel it (R-27805), and nothing else of hers is booked until it rang and was answered. A second flag before it rings moves it to the morning slot at least 6 hours after
  the newest flag: one check-in an episode, never none. A flag after it rang begins a new episode with its own. A flag the screen gives late is timed by its own turn
  (crisis-reach) and keeps its check-in. The hold reads each turn from
  the turn door's one hook (PhoneModel `onScreened`, every source): flagged sets it, a clear lifts it (the door says
  clear only when the model screen is on and read the words in time), unknown lifts nothing, and a late tell after
  unknown is timed by its turn. Other flags (the Bridge's card, the phrase backstop) still set it and are not counted
  twice in the device day. Delete All clears the hold. With a Bridge that answered within a day the Mac's scheduler
  counts and the iPhone books nothing but a hard moment's check-in; the one day that can hold more than 2: the phone's lines that rang before the
  Mac answered again, plus the Mac's own (at most 3 moments a day). Her first evening on a simulator
  (FirstEveningUITests): not measured; Compile's probe skips it, for it needs the first-evening job's pairing link
  (Compile 47741648011).
- **The names list inside the iPhone app:** `given_names.txt` (the given names that file after "call me" when typed
  in lower case) is an AmikaCore package resource. SwiftPM finds it on Linux and in the Mac package tests; whether
  Xcode copies it into Amika.app is shown only by `AmikaPhoneTests/GivenNamesShipTests` running on a Mac (a compile
  probe names it). The loader fails closed, so if the file were missing every lower-case name would be dropped without
  a sound. Not measured until that test has run green on macOS (round 20).

## Sizes (measured in the build, not on a phone)

From IPA run 49594627242 on 2130e1a1 (artifact 16907719211, kept to 2027-01-14), the build the lead hands over:

- **Download:** the .ipa is 188.3 MB (the limit this project sets is 200 MB): **11.7 MB to spare**.
- **Unpacked from the .ipa:** the iPhone app is 216.6 MB, made up of her voice and VAD 98.5 MB, the crisis screen
  77.3 MB, llama.framework 14.0 MB and the rest 26.8 MB. The Watch app is 38.0 MB.
- **Her mind:** downloaded later, inside the app: 2.5 GB, and the iPhone asks for 3.5 GB free first. Under 3.0 GB of
  memory for Amika, the setup warns before the download and does not block it.
- **Not measured:** the size iOS shows in Settings > General > iPhone Storage, and on the Watch; her mind's memory
  on an iPhone.

## A very long number before "k" or "grand" (fixed in the installable build)

The build on a6356f0a (IPA run 49056610660) stopped (a trap) when a number of 17 or more digits, or a 16-digit one
from about 9.2 quadrillion up, came right before "k" or "grand". The build on 2130e1a1 (IPA run 49594627242) carries
the fix (1a1e9cfe): a number over 15 digits is not read as one, in the k / grand form, decimals, fractions and runs of
number words (`AmikaCore/Sources/AmikaCore/BrainCare.swift`, `numbers`, `longest = 15`). Tested in the build's tests
(`AmikaCore/Tests/AmikaCoreTests/RecallLongRunTests.swift`, `amika-brain/tests/test_recall_long_runs.py`), not on a
real iPhone: not measured there.

## Limits of a free Apple ID

- **7 days.** The apps stop opening after 7 days. Run `resideload.sh` again; Settings warns a day before. A paid
  account makes it a year (docs/INSTALL.md).
- **App limits.** At most 3 sideloaded apps at once and 10 App IDs per 7 days. Amika uses five bundle IDs: the
  iPhone app, the Watch app, the complication, the widgets and the "Share to Amika" share extension
  (`<prefix>.amikawatch.share`, hands-more step 5) (docs/INSTALL.md; docs/PET.md). A fresh install with a new prefix
  takes 5 of the 10.
- **No push.** No remote notifications, no PushKit or CallKit "call", and Live Activity updates are local only. Alerts
  while the app is closed are planned through Bark (D-005; docs/V15_DESIGN.md, section 5).
- **No Time Sensitive notifications:** the hourly is an ordinary notification (docs/HOURLY.md, 1e).
- **No Siri capability.** The Shortcuts actions are meant to run from the Shortcuts app; that, Siri phrases and the
  Action Button are not measured on a device (AmikaWatch/Interaction/AppIntents.swift).
- **Focus status is not read:** its capability was not checked for a free account (AmikaWatch/Interaction/DeviceState.swift).
- **App Group:** whether automatic signing adds it without trouble is not measured. Without it the complication shows
  Amika without counts (docs/PET.md). The widgets, Live Activity and complication also read her art pack from there:
  without it they show the soft glow though Home shows her. TestFlight builds made with `extension_app_group` off are
  like that: the iPhone and Watch apps keep the group, the extensions lose it. Such a build says so in Settings under
  "Her look", and her checkup marks widgets, Live Activity and complication "no App Group in this build" (the build
  stamps `AmikaExtensionAppGroup` in the app's Info.plist). The cure: tick App Groups on the widgets' and the watch
  face's identifiers in the developer portal, then make a build with `extension_app_group` on.
- **Only a 3D model imported:** Home shows the model, but the floating window, widgets, Live Activity, notifications,
  Watch and Mac cannot run it and show the soft glow (notifications: no picture). Import an art pack too and they show
  her. Her checkup marks these surfaces "not as Home".
- **A damaged art pack** is noticed when her base picture is gone, cut short or no picture; bytes changed at the same size
  are not. A damaged pack from the Mac is not downloaded again by itself (same version): importing or removing it heals it.
- **Her art after changing builds:** a pack kept without the App Group moves into the group's folder when a build has the
  group. The other way round it can't be reached: a build without the group shows the glow until she is imported again,
  and Delete All in such a build can't delete what a build with the group kept.
- **Care on the Watch's own surfaces:** the Watch face's still turns calm while a crisis card is up on the Watch; an
  episode that is only on the iPhone does not reach it.
- **Safe Mode is the apps':** a widget's process has no crash guard, so widgets keep showing her pack while the app rests it.
- **No free tool proven to install the Watch app** other than Xcode. AltStore cannot; WatchBridge is untested
  (docs/REUSE.md).
- **No App Store crash reports** for sideloaded apps (docs/REUSE.md, section 5).
- **Outlook Disconnect does not revoke at Microsoft:** Microsoft's sign-in service lists no revocation endpoint, so
  the Bridge deletes its Outlook sign-in and the app tells the user to remove the app in their Microsoft account's
  app permissions (docs/PHONE_WIRING.md, decision 2).
- **Talk on the iPhone has no Lite fallback:** with the Mac asleep the Talk button says "Bridge offline - Check Mac is
  on" instead of answering as Lite Amika (docs/PHONE_WIRING.md).
- **Public Wi-Fi is told by subnet**, not by network name: a network with your home's address range passes as home.
  A crash while the app is in the background is not noticed (docs/RESILIENCE.md).
- **A Stop can hold the next turn on the iPhone:** after a Stop during a cold load or a long prompt read, the next turn waits until her engine returns (the app waits for her turn to settle; an engine that never returns holds it). The fix is a deadline that drops the unfinished turn (lead's decision: deferred). After a talk-over, the old turn's Chat lines can come after the new turn's (phone-turn; fable-review-app round 6).
- **Her memory files a place, a job or a name only when it is written like one** (round 15): "i live in leeds" or
  "I live in bosnia and herzegovina" (no capitals) files no home; "My name is Sam taylor" and "My name is O'Neil-Smith
  the third" file no name; "I'm starting at Channel Four" or "Formula One" files no job (a name ending in a number word
  reads as a label like "Square One"). Talk with a capitalised word still files: "I've moved to Decaf after lunch." is
  filed as a home (1 of the 30 lines in AmikaCore/Tests/AmikaCoreTests/Fixtures/talk.json).
