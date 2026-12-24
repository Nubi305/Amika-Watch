# Changelog

Versions follow semantic versioning. The apps and the Bridge are all at 0.1.0; nothing has been released yet.
Everything below landed on 2026-12-02. Unless a line says so, nothing here has run on a real Watch, iPhone or
OpenAmika: it is tested in CI, in simulators and against fakes (see docs/KNOWN_ISSUES.md).

## Unreleased (v1.5)

### She helps them reach people and get to places (docs/briefs/reach.md; branch claude/v15-reach)
- **Calls.** "Call Mina" by name through Contacts, typos and "call back Rowan" and "call my sister" read; two Minas
  asks which and a full name answers it; a name that is no contact is never dialed. From the Watch with the iPhone
  away, the Watch opens its own call prompt. "Who just called", "did I miss a call", "hang up" get one honest line:
  iOS tells an app no caller. After a call they were on (a minute or more) or one that went unanswered, she offers
  once, as a counted unprompted line, to take a note or help text back, naming no one.
- **Texts.** "What did Rowan say", "read my texts", "answer that", "tell Rowan I'm ten minutes out", "pause replies"
  from the iPhone and the Watch, read from her-messages' own state; nothing goes without their yes unless they chose
  that person and She Sends for Me is on; her-messages' guards are as they were. Reply for Me's setup has an Open
  Shortcuts button, a ten-minute "Test With a Real Text", and a status row that says "Working" only when a text
  reached her in the last 3 days, and otherwise that she cannot tell, and what to check.
- **Places.** "Take me to the pharmacy", "directions to the airport", "navigate to …", "how do I get to …" (with
  "on foot", "by bus" and the like when they say so) answer with Maps' time and an **Open in Maps** button under
  her line; Maps opens only when they tap it, on the iPhone or, asked from the Watch, on the Watch. She opens
  nothing by herself. "Nearest pharmacy", "how long to the airport by transit", "how long to get home" and "what's
  around here" carry the same button. "Where am I" answers with the street and town from the phone's own location,
  kept nowhere. When iOS has not allowed Amika their location she says exactly that, with an Open Settings button.
  "Remember where I parked" / "where did I park" / "take me to my car"; "tell Rowan when I'll be there" writes the
  text with Maps' time and asks first. A place reminder's confirmation now says where it is listed. Every time and
  distance is Maps' own. The way-there asks are read by structure (ReachWays.swift): on the quarter of
  evals/reach/ways.jsonl kept back, 122 of 122 way asks, 6 of 6 "where am I", and 38 of 38 look-alikes left as talk
  (the first held-out runs left 28 of 29 and then 37 of 38 look-alikes alone, before fixes made from the other
  three quarters only).
- What iOS does not allow is in docs/KNOWN_ISSUES.md ("Calls, texts and places she is asked for"). Measured: the
  made-up day of 90 (evals/reach), 48 right and 11 wrong before, 87 right and 0 wrong after, on Linux, for the rules
  in AmikaCore. Not measured: anything on an iPhone or Watch; the Apple-only glue (PhoneReach.swift, ReachWatch.swift,
  ReachButtonRow.swift) has not been compiled, and ReachUITests (a tap on the button of a made-up place) has not run; the reviewer's blind set of 120.
### She keeps her day going when the app is not opened (the lead, 2026-12-23; D-27834, awake's first part)
- At the iPhone's hourly background wake she books again what an opening books ahead: habit check-ins for today and
  tomorrow (and the Watch's list), birthdays and dates within the week, and what they asked her to bring up. Until now
  only opening the app did that, so after two days unopened the check-ins stopped. Each pass is the one an opening
  runs: it leaves what is booked when its source does not answer and books nothing in a care episode. Not her
  leave-time nudges (their planner asks where they are with the app in front), nothing that asks her mind, no Live
  Activity. Not measured: how often iOS gives an app this wake (it is iOS's choice, less in Low Power Mode and for an
  app seldom opened).
### Her first message after install does not wait for her to read her own character (the lead, 2026-12-23; D-27836)
- Once her model is loaded ahead (D-27832) and has read nothing yet, her fixed prefix (her character and example
  exchanges) is read ahead too and its state saved (`MindGovernor.prime`, `BrainPersona.primeRequest`: her prefix, one
  short message of nobody's, one token). Their first message then reads only its own words. It never loads a model,
  never runs on a model that has read something (so it takes no conversation out of what her engine holds), never
  runs in the background, and is cut, not moved to the CPU, when they leave. Measured on Linux with llama.cpp itself
  (the tiny test model): 199 tokens read ahead, then the first message reads 38 where an unprimed engine reads 204, the
  same words; a later launch restores what was saved. On the product bar's simulator that first read was 2,664 tokens
  and 39 s (Stability 51292323551). Not measured: an iPhone; the product bar with it.

### She reads only what is new, turn after turn (the lead, 2026-12-23; D-27835)
- Every reply of hers is ended by the app once her line is whole, with a cut, and the cut lands while the next token is
  being read. Her engine then threw away everything it held, so no turn reused the one before: each turn restored her
  saved prefix and read the whole conversation after it again (product bar 51292323551, on the simulator's CPU:
  prefix=restored on 42 of 42 turns, 241 to 670 tokens read again each turn, her first word a median 13.8 s after
  Send). The cut token is now taken out and what was read before it is kept (`MindLlamaEngine.reply`; llama.cpp b13004
  takes an aborted token out itself). On Linux with llama.cpp itself: after a cut reply 206 of 206 tokens are held, the
  next turn reads 69 tokens where it read 275 from nothing, and says the same words as an engine that reads the prompt
  from nothing. Not measured: the iPhone's GPU, where a cut may land between tokens and reuse may have worked already.

### Her first word after the app is opened (the lead, 2026-12-23; D-27832)
- Her model is loaded as the app comes to the front and when her download ends, not when the first message is sent
  (`MindGovernor.loadAhead`, asked by `PhonePocket.readyAhead`). Her GPU model is freed each time the app leaves the
  front, so until now the first message after every return began with the load. Only where the plan for that moment
  answers with her model (memory, heat and battery allow it) and not in Low Power Mode; nothing is loaded once the
  app has left the front again; a reply that comes meanwhile waits for the load and uses it; unused for five minutes,
  it is unloaded as after a Talk; a memory warning frees it. Measured: on the product bar's simulator the load was
  41.9 s of the first turn's 101 s (Stability 51255795556). Not measured: the load's time on an iPhone, the battery
  it costs to open the app without writing to her.

### Her first word, later in a conversation (the lead, 2026-12-23; docs/PHONE_FIRST.md "The learn call beside her turn")
- On an iPhone with 6.5 GB of memory or more, her learn call (what to remember, after each turn) now runs in a small
  context of its own, so her next turn reads only what is new and not the whole conversation again. It was a Lab
  switch, off; the switch still decides once touched. Measured before on Linux: peak memory 1.0313x, every reply the
  same. Why now: on the product bar's simulator her first word came 7 s after Send on turn 3 and 26 s on turn 35.
  Not measured: any iPhone.

### Care after a hard moment (docs/briefs/care-after.md, week-sim's M1 to M4; docs/CRISIS.md)
- On a message the crisis screening flags, a sentence of her model's is said between her two fixed lines only when it is
  one of 72 whole sentences on a list; anything else is dropped (it was the other way round: a list of bad ones).
- Every turn after it is care too, until the morning check-in: a kind line, no jokes, plans or new topics. This starts
  only when a phrase is flagged, in that message or with the one before, and so do the fixed lines above. A message only the
  screen's model flagged (it flags about one ordinary ask in ten) has the card beside her own reply, as before: the reply is
  checked, "I'm here, and I'm staying." and the help line are added when missing, and the next message is an ordinary one.
- Her care words come at once: her model is no longer asked on those turns (they took 9 to 19 seconds).
  The time, the date, the weather, a reminder and "You have something at 4 pm." are answered by the app itself, with no
  title, name or place, and only when the message is nothing but that; sums and other questions wait.
- On a flagged message her help line is followed by the emergency number the help card shows.
- On the Watch, a help card closed while she is still answering stays closed when that answer ends.
- If they never answer the morning check-in, she is back 24 hours after it, with a plain, gentle hello.
- Talking to her the same evening no longer cancels the morning check-in, and her other unprompted lines wait until it
  has come and been answered.
- The check-in is outside the daily count: with "Speaks first" at 0, on a day whose places are taken or while a Mac
  answers, it still comes, at its own time, and it uses up no place. It is booked the moment a message is flagged. Only
  quiet hours move it.
- With no check-in booked ("Morning greeting" off, or no notifications), she asks how they are the first time they talk
  from that morning on, once; their answer ends the careful time. Settings says so under "Morning greeting".
- What they say in the hour before a flagged message and until the next morning stays in the conversation and is never
  a fact, moment, thread or promise of hers, on the iPhone and the Mac alike.
- The crisis card no longer waits for her reply (it came 44 seconds after Send on build 51, when she had finished):
  typed words the phrases flag have it at Send, spoken ones as they are heard, and a flag only the model gives the
  moment it lands. The same on the iPhone's Chat and Home, the Watch, a wrist errand and the Mac app, by every mind.
  Her calm face starts then too, and her voice waits for the card. One card, which her line takes over; a Stop, a lost
  connection or a relaunch keeps it, also one between her line landing and Chat being saved. The card's switch in Settings still decides whether it shows.
- On the Watch's Talk screen the card that comes before her words has their room at once (the 40 mm had about 21 pt for
  it), and if the message that brings it does not get through, the iPhone sends it again at once.
- On a message a phrase flagged and every turn of the careful time after it, no words a mind wrote are shown, said, sent to the
  Watch, saved or handed to the Mac unless all of them are on that closed list; she says her fixed care line instead. The
  same for her own mind, the Mac's, Lite, Apple's model and a Look. Words already on screen when a flag lands are
  replaced, and her voice stops. Replies on those turns come whole, not word by word.
- Not measured: a real evening with a real person, on a device.

### One look: the built-in drawing is gone (docs/briefs/one-look.md)
- A build whose widgets and Watch face lack the App Group says so in Settings and in her checkup, with what fixes it;
  their glow no longer tells VoiceOver that nothing was imported.
- Safe Mode shows one still picture of her pack, small and behind the pack's own crash guard; if that can't load either,
  the glow, and VoiceOver says "Her art is resting while Amika recovers".
- After a pack is replaced or removed, and after an app update, the widgets, the Live Activity, the Watch face, the
  floating window and booked reminders show the new one: decoded pictures are kept by the pack's version.
- A pack kept by a build without the App Group is drawn from where it is and moved once to the group's folder, so a later
  build with the group never loses it (the newer of two packs wins; the old copy goes only after the new one is whole).
- Home: the small dark square beside the message field is gone (the floating window's inline layer is covered with the
  page's colour, not hidden; whether iOS still starts the window by itself from there is not measured: a simulator can't
  show it), and her light fades out on its own instead of ending in a pink box around her.
- Replacing her pack can be stopped at any moment (the app killed) and one whole pack is left: the next
  launch puts it in its place. Delete All during an import, a download or the move is finished at the next launch too.
- Publishing her state no longer reads her pack's record from disk on the main thread: it is read once at launch, off it,
  and set with each change of the pack.
- A kept pack that can't be read says it is damaged and offers the import.
- In a crisis episode her still on the Lock Screen, in the widgets and on the Watch face is the calm one, never happy.
- The drawn face and body are deleted. Every surface (Home, floating window, Watch, widgets, Live Activity, notifications,
  Mac) shows what one function picks (`HerLookSource.now(on:)`): her imported 3D model, else her imported art pack, else
  a soft glow that is no character, with "Bring her look in" on Home.
- Only Home and Welcome can run the 3D model live; the other surfaces show her art pack, or the glow without one.
- A lint (`lint_one_look.py`) fails the build when any target draws a character from anything else.

### She's alive on the Apple Watch (docs/briefs/watch-alive.md)
- Step 1: her Watch face breathes, blinks, glances and moves her mouth with her voice at a rate the Watch can afford
  (15 frames a second idle, 30 while she speaks; every blink still lands on a frame), and is sleepy late at night
  (heavier lids, a slower breath, a slight droop). She is a still frame with the wrist down (the app not in front),
  in Always On and in Low Power Mode, where only her mouth moves while her voice plays. Low Power is now observed, so
  turning it on or off stops or starts her at once on every device. Tested on Linux (WatchAliveTests); not yet seen
  on a real Watch.
- Step 2: she taps your wrist. Her first word, booked on the iPhone after the one proactive gate and its daily budget,
  reaches the Watch when the iPhone is locked or away (iOS hands it over with the haptic its level asks for). The Watch
  draws it as her face and her line, and a tap on it, or its Talk button, opens the app listening; the turn goes to the
  iPhone like any Talk. Nothing new is booked or counted. The check-in after a flagged turn shows only its fixed line
  with her calm face (R-2200), and kept-off words stay off. Tested on Linux (WristTapTests); not measured on a Watch.
- Review-64 fixes: on the Watch her face keeps care (still and soft) while a crisis card is up, and the check-in card
  is drawn in care too. The private PNG set (20 fps) and her full body (60 fps) now pause with the wrist down, in
  Always On, and in Low Power while she is quiet, as her placeholder glow does. A Watch UI test shows the long look with
  her line and face, and that the check-in shows only its fixed line (WristTapUITests; it runs in the lead's CI run).
- Step 3: talk from the wrist. A raised wrist, or a tap on her line, may wake the app before the iPhone's link is up:
  the person speaks at once, what cannot leave yet is held in memory for that turn, and it goes in order when the link
  comes back within watch-link's 5 s grace. Past it Talk says what is true, in watch-link's words: "Not sent" when no
  word left the Watch, "I'm not sure it went through" when some may have (her answer, and its crisis card, is still
  taken if it comes). A long wait with the iPhone away is no longer called "Amika is taking too long". A Talk asked
  from outside (her line, Siri, the control) opens the Talk screen, so the live mic is never behind another screen.
  Tested on Linux (TalkUplinkTests) and in WristTalkUITests; not measured on a Watch.
  After a failed turn the Talk button itself is Retry, so on a 40 mm Watch the words are no longer pushed under the
  clock; "not sure it went through" offers no Retry, since the iPhone may still answer.
- Step 3, review-64: a crisis card on the Watch now stays until the person closes it (it has a Close button) or until
  her own reply to a turn begun after it has arrived and is not care itself. Starting a turn, a timeout, a lost link,
  idle time, another errand and a relaunch no longer take it down (AmikaCore WristCard; only that a card is up is kept on disk, never
  why, so after a relaunch it also shows the line for a danger to someone else). The Errand screen shows this same
  card, and her caring picture goes up and down with it. With a card up, Talk's words and the helplines share one scroll. Also: the link's grace is counted in time, not
  tries; "not sure" becomes "Not sent" with Retry once the iPhone says it stopped waiting; a Talk asked over another
  screen shows Talk before the mic opens; words still held when the app was killed are said to be unsent, once.

### Room in the .ipa: her voice downloads with her mind (docs/briefs/ipa-room.md)
- The .ipa was 205.2 MB, over the 200 MB bar (crisis-fix TestFlight run 50655562666). Her Kokoro voice (94.8 MB)
  leaves the app: it downloads with her mind (one ask with both sizes, one progress line, the voice first), or on its
  own (95 MB) from Settings > Lite Amika when the Mac is her brain. Until it is here she replies in text; a stopped
  or paused voice download says so, with Try again or Resume. The crisis screen, the meaning factors and the VAD stay
  in the app: the crisis card works the moment the app is installed, with nothing downloaded.
- check_ipa.py lists each app's largest files and Mach-O binaries, and refuses a downloaded model's file in the
  .ipa; phone_models.py fetch first removes any file in PhoneModels/voice that is not a bundled one.
- The iPhone's two Silero VADs are different models for different readers (FluidAudio's 256 ms streaming one, the
  Watch's 576-sample conversion), so both stay (about 2.4 MB).
- Not measured here: the new .ipa size (measured on CI by check_ipa.py), the voice download's time on a real iPhone.
### Her own notes (docs/research/REPO_SWEEP_2026-12.md, idea #8, the notes part)
- She keeps notes to raise something later, apart from their reminders: when they ask ("ask me tomorrow how the
  interview went", "can you check in with me about the move tonight?"; "remind me" stays a reminder of theirs). Her
  answer is fixed words.
- What she said she would do in her reply ("I'll ask you tomorrow how it went") is memory-time's promise list, the one
  source and the one list on the memory screen ("What she said she'd do"). Her notes book only a promise to ask, remind or
  check in that names a time, at that time (never sooner than half a day after), and mark it raised there once it
  rang; "I'll look into that for you" or "I'll let you know" stays in the conversation (review-53).
- She raises each once at its time with fixed words ("You asked me to bring this up: ...", "Coming back to what I
  said: ...") through the one proactive gate, held in quiet hours, a care episode, a snooze and the check-in window
  after a flagged turn. What the person asked for (their "ask me ..." note, or a promise their own turn asked for
  with a sentence aimed at her that names a time: "remind me to ... tomorrow", "can you check in with me ... tomorrow";
  not "don't remind me", an aside like "I have to make sure I ...", "Remind me what we said ...?" or "Ask me anything";
  her line drops her sentence's time words) is theirs and not counted in the day's 2; a promise only she inferred
  from her reply is counted (review-53, D-66001). Nothing is taken from a flagged turn; a later flag on the turn
  drops its note, and no promise is raised after words of crisis.
- The memory screen lists what they asked for ("She'll bring up") with Forget. At most 20; a note goes 14 days after
  its time. Delete All removes them. Not measured on a device.

### Habits (docs/research/REPO_SWEEP_2026-12.md, idea #8, the habits part)
- They name a habit in Chat ("new habit: drink water at 9am", "help me make a habit of walking 20 minutes at 7pm");
  her answer is fixed words. She checks in at that time every day ("Time for drink water. Tap Done when it's done."),
  with no model call, through the one proactive gate: asked for, so not counted in the day's 2, and held in quiet hours,
  a care episode and the check-in window after a flagged turn.
- One tap Done on the notification (and the Watch's mirror of it), in the Watch's Habits list and on Home. The streak
  and the week's seven dots show on the Watch and on Home. A missed day is never named: the streak restarts quietly.
- On Home, the Habits card (absent with none) adds one, changes its time, undoes today's Done or removes it. At most 8.
  Delete All removes them. Not measured on a device.

### Birthdays and our dates (docs/research/REPO_SWEEP_2026-12.md, idea #9, the dates part)
- She reads yearly dates from what they say ("my mom's birthday is March 3", "tomorrow is Sam's birthday"), each read
  against the real time of the message it came from, and keeps the first day they talked as our day. Their contacts'
  birthdays too, only with "Birthdays from your contacts" on (off by default; iOS asks there).
- Each is marked once a year in fixed words: someone else's the day before ("Tomorrow is Sam's birthday."), theirs and
  ours on the day, through the one proactive gate (counted in the day's 2 unprompted lines). A day-before line the gate
  holds waits no later than the start of the day itself; then the day's own line ("Today is Sam's birthday.") takes its
  place under the same id (review-53). Nothing in a care episode or the check-in window; a flagged turn tells nothing
  and drops what it told.
- Forget leaves no name behind: what rang, what they forgot and the gate's record keep only a hash of the date's key
  (review-53). With "Birthdays and our dates" off, the contacts switch goes off too and nothing is read from Contacts.
- The list is on the memory screen ("Dates she remembers") with Forget; Delete All removes it. Settings > Moments has
  the switch. Not measured on a device.

### Her evening and weekly recap (docs/research/REPO_SWEEP_2026-12.md, idea #7)
- An evening recap at 20:30 and a weekly one on Sundays at 18:00 (local wall clock), each switchable in Settings >
  Moments, built from sections they switch on and off: tomorrow's calendar (the next week's, weekly), their
  reminders done and still waiting, a health summary (off until they turn it on, and only with AGENT.md's
  health.read set to run: a recap never asks iOS for access) and tomorrow's weather. A section whose source failed
  is left out and the rest still go; with nothing to say there is no recap. Each health number names its source
  ("8,214 steps today (iPhone)"). Fixed templates, no model. Through the proactive gate, passive (no sound).
- Her morning line moves earlier when they are up: when last night's sleep data has arrived (read on the next return
  to the front or background refresh), or when a Shortcuts automation on waking or a Focus ending runs "I'm Up".
  Only earlier on the same day, never before 4 a.m., and through the gate again.
- Not measured: when iOS runs the background refresh or the automation, the recap and the moved morning on a real
  iPhone, and HealthKit's source names on a device.

### Reminders that land: four strengths (docs/research/REPO_SWEEP_2026-12.md, idea #3)
- A reminder's strength comes from the person's own words, and the strength words are taken out of what she reminds
  them of. Gentle (plain words): her notification with Done and the snoozes. Firm ("with a countdown"): a Live
  Activity counts down on the Lock Screen and in the Dynamic Island from 15 minutes before, with Done and Snooze 10 min
  as interactive App Intents. Urgent, only when they ask for it ("make it an alarm", "even if I'm on silent"): an
  AlarmKit alarm that rings through Silent and Focus. Persistent ("keep reminding me until I do it", "every 20
  minutes"): her notification comes back every 5–30 minutes (10 by default), at most 6 times, until it is marked done;
  Done, a snooze, a move or their answer to her ask takes the rest back. Her "Okay" says how it will land.
- A tap on the countdown is saved in the App Group first, then answered through her needs-you list; a Done is never
  rolled back (a reminder marked done before it was due stays done when it comes due).
- The Watch's outbox: her needs-you list and reminders set on the wrist that cannot reach the Watch wait (the newest
  50, up to 24 hours; a newer list replaces an older one) and go when the Watch is back in reach. Delete All empties it.
- Not measured: the countdown, the taps from a locked phone, the alarm through Silent and Focus and the outbox's
  delivery on a real iPhone and Watch. A firm countdown further off than 15 minutes starts when the app is next in
  front (ActivityKit starts one only then); the Home Screen widget has no Done button yet.

### One gate for everything she says first (docs/research/REPO_SWEEP_2026-12.md, idea #4)
- Her morning line, follow-ups, the "Did you …?" ask and leave-time nudges all pass one gate in code before they are
  booked. Quiet hours are start-inclusive and end-exclusive, overnight, on the local wall clock (both clock changes
  tested): a one-shot waits for the window's end, a recurring check is skipped. Her daily budget of 2 is counted by
  the local calendar day, not UTC (tested in Los Angeles across the UTC midnight). The same topic rests 4 hours, and
  the same words are never said twice. A snooze (1 h, 4 h, 8 h, until 9 AM) holds her. A care episode holds every
  line but the fixed check-in, which the gate never holds (R-2200). On a call or in the car the card stays and her
  voice waits. A new line replaces an unread one of its kind. The iOS level comes from need: passive, active or
  time-sensitive, never critical. Every hold has a reason code, counted with no words; Delete All clears the ledger.
- Leave-time nudges are not counted in the budget (their time is the point). In a care episode they are extras
  (ruling D-65701): none is booked, and those already booked are withdrawn when it begins. The person's own
  reminders, timers and alarms never pass the gate and still ring.
- Review 52: rewriting a pending reminder (a care episode began, the Lock Screen switch changed) can no longer delete
  it. The new line goes under the reminder's other id and the old one is removed only once iOS confirms the new; a
  refusal or no answer in time leaves the one they set pending, as her list says. A Lock Screen Snooze before the
  time goes the same way.
- Review 52, the rest: her "Did you …?" about a reminder is planned after her own lines, so it only takes room the
  day still has and never her morning line's place. Closing a reminder from her chat ("done", "push it to 8") takes
  a booked ask about it back at once. A Delete All that starts while reminders are rewritten or leave nudges are
  planned stops that pass, and what it booked meanwhile goes. Her morning line adds the day's weather and events
  only when it rings within 24 hours; a line booked further ahead says only her greeting, gets the day's facts
  when the app is next open within 24 hours (and again when they are 6 hours old), and, if nothing rewrote it,
  speaks the day as read when it is opened.
- Review 52 re-check: a persistent reminder's "Still waiting" follow-ups are written again with the reminder when a
  care episode begins or the Lock Screen switch changes (also after it first rang), each the same safe way: the new one
  first, the old one only once iOS takes it. The Watch's outbox keeps each entry until the Watch answers it; a send that
  fails leaves it for next time. One budget for what she says unasked: 2 a day, counted by the gate; a line iOS refuses
  or never confirms gives its place back. The recaps and dates they switched on are not counted but still keep quiet
  hours, care and "Keep her words off". A line held until later (the quiet window's end) is booked then, within its
  day, instead of being dropped.
- Not built: the snooze presets have no button yet; the Watch's own first words do not pass this gate.

### Her reminders, in her words (docs/briefs/remind-me.md, item 1)
- A reminder she booked on the iPhone comes due as hers: "Amika", her line written at booking from fixed templates
  ("It's 5. You wanted to call the dentist."), and her picture when the person imported an art pack. No model runs
  at fire time. Time-sensitive, never critical.
- Its buttons are Done, In 10 minutes, Tonight and Tomorrow morning (they were Done and Later (1 hour)). A tap opens
  her chat with the reminder in context: "push it to 8", "in 20 minutes", "tomorrow" move it; "done" closes it. A
  done, a snooze or a move is recorded, so she does not ask about it again.
- In a care episode her lines are plain, and pending ones are rewritten plain; they still ring.
- Settings > Moments: "Her reminders on the Lock Screen: show the words", defaulting to iOS's Show Previews. Hidden,
  the line says only the time and that it is a reminder.
- Tested in AmikaCore with made-up reminders, snoozes across both clock changes included. Not measured: delivery
  timing on a real iPhone, the Watch's mirror of the notification and its buttons.

### Her morning, in one line (docs/briefs/remind-me.md, item 2)
- Her morning line now carries the day after it, built by rules with no words added to her prompt: the day's events
  ("Today: the dentist at 9:30 and team lunch at 1, and 2 more."), how many reminders are due, the weather only when
  it matters (rain, snow, freezing, hot) and list items. Under 30 words in all. Only from the tools the person turned
  on (calendar, reminders, weather with location already allowed). Nothing extra in a care episode.

### Time to leave (docs/briefs/remind-me.md, item 3)
- For a calendar event with a place in the next 3 hours, a nudge at travel time plus 10 minutes ("Leave in 10 to be at
  the dentist by 3."), from MapKit's ETA, re-checked once 30 minutes before it rings. Only with the calendar, places
  and location all on. Tested with a made-up ETA source. Not measured: live MapKit ETAs; the re-check runs only when
  the app comes to the front.

### She asks how it went (docs/briefs/remind-me.md, item 4)
- For a reminder to do something that rang and that they never closed, she may ask once at her evening slot, at least
  2 hours after it rang: "Did you get milk?". A fixed line, no model. At most one a day, within the day's cap of 2 and
  never displacing a line. Never in a care episode or after they asked for space, never about anything they closed
  (Done, a snooze, a move) or cancelled. A close before it rings takes it back; their next turn after it rang answers
  it and closes the reminder. Its own switch in Settings > Moments, "She asks how your errands went", on by default;
  turning it off takes back an ask already booked.
### Safer Import Her Art (review 49)
- A crafted clip video can no longer crash the import; a PNG or video too large to draw is refused with a plain
  sentence; zips made with Finder's Compress (with `__MACOSX/`, `.DS_Store` or a folder around `layers/`) import;
  the Watch is not sent clip videos and a Watch target is at most 24 MB. Tested on Linux with made-up files.

### Her whole figure on Home (the lead's round of 2026-12-19)
- With her full body on, iPhone Home fits her whole figure, head to shoes, between the greeting and the message bar
  with a small margin; the speech bubble goes beside her when there is room, else above her, and scrolls in its band
  when long: nothing covers her hem or feet. Accessibility text sizes, Reduce Motion and the Watch are unchanged.
  Checked by a UI test on the simulator with a made-up pack (and at the iPhone SE size, emulated on the same
  simulator); on a device: not measured.

### She moves like a real person (docs/briefs/alive-body.md, step 7; docs/research/MOTION_SPEC.md)
- Blinks at about 17 a minute idle and 24 talking, at random gaps, with a blink on big glances; eyes that jump and
  hold, on you most of the time while you speak; breath at 15 a minute that never repeats; hips and torso sway on
  noise; her weight shifts every 20–60 s with an anticipation; a hair touch, a look around or a hand rub every few
  minutes, never the same one within 5 minutes.
- While you speak to the Watch she nods at your pauses and reacts within 250 ms of you finishing. While she speaks
  her head follows her voice and her mouth leads it by 150 ms. Reduce Motion keeps only breath and blinks.
- Clips can be HEVC-with-alpha videos (iPhone and Mac; the Watch keeps PNG clips), checked on import.
- Held to the spec's numbers by tests over simulated minutes; how it looks on a device not measured.

### Hands in front of her face (docs/briefs/alive-body.md, step 6b)
- A clip frame can carry a `front` layer drawn over her live head, so a hand at her hair or chin shows in front of
  her face. Tested with made-up frames only; how it looks on a device not measured.

### Her art from a file (docs/briefs/alive-body.md, step 6)
- Settings on the iPhone has "Import Her Art": pick a pack zip in Files and her art (her full body and gestures
  included) comes in with no Mac. A zip with anything unsafe or incomplete is refused and nothing changes; Settings
  says which part failed. The Watch gets its art from the iPhone as before. Delete All removes it. Tested with made-up
  packs only; import time on a phone not measured.

### Her weight and gestures (docs/briefs/alive-body.md, step 5)
- She stands in contrapposto: her weight moves from leg to leg every 2–4 s, never evenly, the hip up on the weight
  leg, the other knee bent and her shoulders tilted the other way.
- She gestures with her whole figure: a pack can carry clips of her redrawn per pose (art/MANIFEST.md, Clips), and
  she waves at a greeting, puts a hand to her chest when thanked or touched, tucks her hair or clasps her hands when
  shy, puts her hands on her hips when playful, a hand at her chin when thinking or asking back, and shrugs at "I
  don't know". Her own live face stays on top and keeps talking. At most one every 20–40 s, never in care or with
  Reduce Motion. Her painted arms keep to small sways. Tested with made-up frames; frame time not measured.
- While the crisis screen's care holds (the iPhone's speaks-first ledger; on the Mac, a reply with a care notice) she
  makes no gesture, only the calm idle. A clip's frames are decoded a few at a time within 64 MB, never kept whole.

### Her full body (docs/briefs/alive-body.md, step 1)
- Settings > Appearance on the iPhone, and Settings on the Mac, have "Show her full body" (off until the person has
  seen the preview): Home shows her three-quarter and the Mac all of her, drawn vector from her own face, hair and
  colours, in a kimono-style top, a light-blue sash and a red pleated skirt.
- She is alive all over: breath in her chest, weight shifts, now and then a hair tuck, clasped hands or a look
  around, a stretch in the morning and heavier lids late at night; her twin tails, sleeves and skirt trail and settle.
  Reduce Motion, Low Power and Always On keep her body still. Measured in AmikaCore's tests on Linux; frame time on
  the simulator is printed by AliveBodyUITests; device numbers not measured.
- Her painted full body (step 2): an art pack can carry a tall "phone-full" picture of her, head to toe, shown on
  Home and on the Mac when it is installed (the "Show her full body" switch turns on once for it). She breathes above
  the waist, her head turns and her hair lags as on the bust, and her skirt sways with her weight shifts. Reduce Motion
  and Low Power keep her near-still. The drawn body stays as the fallback. Tested on made-up packs and a drawn stand-in
  figure only; the apps are not compiled here.
- Her painted arms and head never bend too far (step 3): the upper arm turns at most 35° from rest, the forearm and
  hand 70° from the upper arm, the head (and her twin tails with it) 12°, so a painted part never flips
  (docs/ALIVE.md). `art/bodyrig.py render` draws a pack's body per pose exactly as the apps do, for a private preview;
  its numbers are checked against AmikaCore's. Tested on a made-up rig only.
- Her arms bend smoothly (step 4): an art pack can carry each arm as one painted image, shoulder to fingertips, bent
  at the shoulder and elbow without tearing (skinned; shoulder −45…+20°, elbow 0…+100°). The iPhone and the Mac draw
  it with a shader; the Watch draws it unbent. Tested on a made-up arm only; frame time not measured.
- Her own look on the full body: the person's verdict was that the drawn body does not look like her, so an art pack
  can now carry her whole body cut into parts on joints (art/MANIFEST.md "Body"), moved by the same life layer; the
  drawn body is only the fallback until that art is made privately (art/bodyrig.py cuts it).

### When something is down (docs/RESILIENCE.md)
- The iPhone says "Airplane Mode - Amika offline", "No internet" or "PC asleep - Wake PC to talk to Amika", stops
  asking the Bridge while offline and backs off (5 to 60 minutes) while the Bridge is down.
- On a Wi-Fi that is not your home network, plain HTTP to the Bridge is held back with "You are on public WiFi - Use
  Tailscale or VPN, not HTTP".
- The Watch says "iPhone far", "iPhone off" or "Open iPhone app to reconnect", and "Bridge sleeping - last digest X ago".
- A Look, reply or refresh that could not be sent waits (even if the app is closed) and is retried once; a Talk turn
  is not kept: "iPhone is back - Tap Talk to say it again".
- "Low Power - hourly digest only", "Storage full - Delete old chats", and WatchConnectivity's state in Settings > Debug.
- After a crash: "Amika crashed last time - Send report?" sends the app and OS versions only.
- The apps log through os.Logger instead of print. None of this is measured on a device, and its app code is
  compiled and UI-tested only once a macOS CI run on it finishes.

### Privacy and settings
- The Bridge refuses to start when the Look route would use an Ollama cloud model or a remote Ollama, like mail
  sorting already did (`VISION_MODEL`, `OLLAMA_BASE_URL`).
- The Watch keeps at most 120 characters of each message snippet (spec 16.6); the iPhone keeps up to 200.
- The iPhone sends your settings to the Bridge after each change and when the Bridge comes back, one request at a
  time, so quiet hours and the Health Context switch reach it. Not measured on a device.

### Approvals and helper jobs
- When OpenAmika wants to run a tool, a card appears on the Watch: hold it 0.8 s to approve, tap × to deny.
- Nothing runs without your decision; an approval with no decision stays pending.
- A decision that did not reach the Bridge comes back on the Watch, so you can decide again.
- The iPhone's Sparks board shows helper jobs as Running, Waiting for you, Done and Failed, with Stop and answers.
- The complication counts the approvals that wait for you.

### Pairing
- Pair the iPhone by scanning a QR code from the PC (`/pair`, or `python main.py --pair`). The API key is never in it.
- The iPhone finds the Bridge on your Wi-Fi with Bonjour; typing the address and key still works.
- Picking a Bridge on another host no longer sends it your old key.
- Optional Face ID lock for the iPhone app, with one prompt per lock.
- A Demo Mode banner when no Bridge is set.

### Watch interaction
- Three ways to talk: Hold to Talk (the default), Tap to Talk and Voice Chat. Tap to interrupt her in Voice Chat.
- Quick Idea: dictate an idea on the Watch. It waits while offline and is kept 30 days on the Bridge.
- Send to Phone: her answer goes to iPhone Chat, the clipboard and a notification.
- Long answers scroll with the Digital Crown. The Watch can show text as it streams in; today the whole reply
  arrives at once (streaming is in progress).
- Shortcuts actions: Talk to Amika and Save a Quick Idea. Whether Siri reaches them on a free Apple ID is not measured.
- Say "Amika, look" to start a Look. A Look asked during Talk waits for Talk to end.
- Talk does not start in Water Lock or below 5% battery, and the Watch says why.

### Watch screens

- Talk: Replay plays her last answer again (kept in memory for 5 minutes, never on disk). A failed turn shows
  Retry; with the mic not allowed it shows "Type instead", which sends what you type.
- Thread: the reply shows Sending / Sent / Not sent with Retry, and there are Mark Done and Open on iPhone.
- Home: Retry on the "Bridge offline" and "iPhone not connected" banners; Digest, Look, Settings and Quick Idea
  in two rows (44 pt on every Watch); avatar 120 pt; swipe left opens the Digest, swipe up at the end of the page
  opens Settings; "Open Digest" on the hourly opens the Digest.
- Digest: rows show the sender's initial, the source and a one-line snippet, the name bold when it needs a reply;
  the loading rows give up after 10 s with "Couldn't load messages" and Retry; "All caught up" shows her happy.
- Look: "Amika is looking...", Try Again / Cancel after a failed Look, the last description kept for 7 days.
- Settings on the Watch: Health Context, Gmail, Outlook, voice speed, a volume slider, About.
- At 5% battery Look and the hourly are text only. A reply that arrives with the app in the background gives a
  haptic and a notification. The hourly clips, the cached digest, the last Look and her last line together stay
  under 5 MB on the Watch ("Storage full - clearing old digest"); its other small stores are not counted.
- The complication shows the approvals waiting in the circular and corner families.
- Not measured on a device: the swipes, the volume, the background notification, the complication badge.

### Always Listening ("Hey Amika")
- An opt-in switch, off by default, behind a consent screen.
- The Watch notices speech and sends a short snippet to the iPhone, which checks the phrase on the device.
- Nothing is stored or logged; only counters are kept.
- Listening pauses below a battery floor and in Low Power Mode, and after an interruption it asks for a tap.

### Lite Amika
- When the PC is asleep or out of reach, a labelled "lite" Amika answers from Apple's on-device model.
- It runs only on iPhones that support it; elsewhere you get the old offline message.
- Lite turns join the chat history once the Bridge answers again.
- Settings > Lite Amika > Delete Lite Data clears what lite keeps on the iPhone.

### Hourly
- At :00 the Watch taps and shows the time and your digest line; tap it to hear the line.
- When the Watch is charging or away, the iPhone books the hours itself.
- Snooze 1h and Mute Today on either device silence both.
- The Bridge can render the hourly line as a sound (`/hourly/clip`). Until a voice is plugged in, it is a chime, which
  the apps ignore.
- An old digest is never read out as fresh.

### Amika Pet
- A code-drawn Amika with a look for each state: idle, listening, thinking, talking, working, waiting for you, happy,
  sad, asleep in quiet hours, and listening for "Hey Amika".
- She is on the Watch home, the complication (four families), iPhone widgets and the Live Activity.
- She stays still under Reduce Motion.

### Design
- Colours checked for contrast in every theme; iPhone themes pink, dark and light.
- Loading, empty and error states for the Digest and Home screens. An error never shows "All caught up".
- Apple's accessibility audit runs on every Watch and iPhone screen in CI.

### Amika Lab
- Watch and iPhone screens that measure your own devices: latency per step, battery, speaker, mic, haptics, wake
  word. A check reads "not measured" until you run it.
- Send the report to the Bridge (kept 90 days) or export it as markdown.

### Art tools
- `art/generate.py` makes a portrait on your machine from a private reference, with pinned free models. No image is
  committed.

### Installer
- One command sets up the Bridge: `install.ps1` on Windows, `install.sh` on Mac and Linux.
- It makes a fresh API key, starts the Bridge at login, adds a Windows firewall rule for private networks only (if
  you say yes), and prints the pairing code.
- Uninstall scripts; `--upgrade` backs up first.
- `resideload.sh` rebuilds and reinstalls the apps with a free Apple ID and prints when they expire.
- The Bridge now starts on Windows (pinned time zone data).

### Security
- Oversized requests are refused before the key is even checked.
- Requests from web pages are refused; the Bridge has no CORS (D-30).
- Mail that reads like instructions to the AI is marked "Suspicious instructions in message - ignored" and never
  shown to the model.
- A forwarded request can no longer pass as a local one.
- Packages with known vulnerabilities were updated. Bandit and pip-audit run in CI.

### Decisions, docs and tools
- Decisions D-26 to D-38: she speaks at :00, fully alive, our own Amika on the iPhone, Delete All includes backups,
  no CORS, a crisis card, her voice on the PC, Tailscale away from home, calendars from the iPhone, weather from
  Open-Meteo, Home Assistant only with your Yes.
- `docs/REUSE.md`: which free open-source projects Amika can use, with their licences.
- Independent reviews of each piece in `docs/reviews/`.
- `amika-ci` reads a CI run in seconds. macOS jobs run only when a branch touches what they test.

### In progress (on other branches, not in this one)
- Alerts while the app is closed (Bark, encrypted), scheduled tasks, Amika speaking first.
- Heart and rituals: breathing, morning greeting, bedtime; HealthKit on the Watch.
- Our Story: a private nightly journal.
- Voice at :00, streaming replies, a spoken talk loop in CI, and a latency lab.
- Alive art and alive runtime: blinks, breathing, emotions and lip-sync.
- Crisis care, context (calendar, weather, home) and Amika Studio on the PC.
- Delete All of backups (D-29); the iPhone and Watch side of Delete All; installer and CI follow-ups.

## v1 milestones (2026-12-02)

### M6/M7: Bridge operations
- Settings go from the iPhone to the Watch. The Bridge keeps its own copy (`/settings`); the iPhone does not send it
  yet.
- Health Context is opt-in. The Bridge keeps only the latest value, in memory, and never logs it.
- Delete All on the Bridge (`DELETE /data`, confirmed with the word DELETE), including OpenAmika's memory in live mode.
  It leaves no deleted text in `bridge.db` or its write-ahead log, unless a backup holds the file open.
- A daily purge at 03:00 (and at start), and a reminder when the newest backup is over 7 days old.
- `backup.sh` and `backup.bat` with a consistent copy of `bridge.db`.
- Feedback ("she said X, should say Y"), kept 30 days.
- A new API key applies within seconds, without a restart. Public IP addresses are refused.
- Bonjour so the iPhone can find the Bridge. A `/debug` page with times, counts and statuses only.

### M5: Mail triage
- Gmail and Outlook, read on your PC with tokens encrypted in `bridge.db`. The iPhone never holds them.
- Rules first (you replied last, newsletters, muted senders, invites), then a free local Ollama model.
- Mute, snooze and done; replies go to the address you saw, only with your confirmation.
- When an account can't be read, she says so instead of "All caught up".

### M4: Live OpenAmika
- The Bridge talks to OpenAmika's brain, speech to text and voice on the same PC (`OPENAMIKA_MODE=live`).
- Her emotion drives the avatar. Her voice is converted for the Watch.
- Chat history: every turn, at most 500 lines. Tested against fakes only.

### M3: Complication and hourly logic
- Complication entries for the next 24 hours, never showing an old digest as fresh.
- The hourly plan with quiet hours, Snooze and Mute, correct across daylight-saving changes.
- Onboarding steps, Demo Mode, sideload expiry warning, clock drift warning and the error message table (logic).
- The iPhone checks the Bridge every 5 minutes and tells the Watch when it or OpenAmika is down.

### M2: The apps on the mock Bridge
- AmikaCore, the shared Swift logic, with its tests and shared contract files.
- The Watch and iPhone apps: Talk, Digest, Look and Settings over WatchConnectivity.
- Look with two vision routes: a local Ollama model or OpenAmika's camera service. The photo stays in memory.
- `/audio` for spoken turns.
- CI: Bridge tests on Ubuntu; Swift tests, app builds and UI tests on macOS. The first green macOS run came here.

### M1: Bridge skeleton
- API key check, a 10-minute block after 10 wrong keys in a minute, and logs without personal data.
- Mock talk, digest, reply and Look. When OpenAmika is down, a fallback answer.

### M0: OpenAmika discovery
- OpenAmika's real interfaces, read from its source at a pinned commit: `docs/OPENAMIKA_API.md`.
