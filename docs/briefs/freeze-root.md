# freeze-root (Fable): why the iPhone's main thread stops while her reply streams

Fable 5.2 researches (R-013). Read-only on code: commit nothing in the app, push nothing but this branch's notes.
Your final message is the report (the lead reads only that).

## The problem (R-27801: a working product first)

crash-hunt bounded her mind (MindBound, MindCut, cores-1 cap, "still thinking"), so a reply no longer hangs. But its
own release-probe runs show the iPhone app's main thread stopping while her reply streams: in case `mind`, 22 of 28
five-second windows had a gap of 1 s or more, the longest 29.2 s (between first token and done, turn 2); in
`mind-fullbody` 24 of 26, longest 12.9 s. With no mind loaded the runner still shows 3.3-8.7 s, so the runner is
noisy, but 16-29 s is far beyond that. The cause was never found. The bar is under 1 s.

## What to do

1. Pull the release-probe job logs (gh api; artifacts can't be downloaded, logs can) for the lead's Compile runs
   50885353942 (batch62) and 50910941154 (batch63), and crash-hunt's newest ones. The probe prints `mainGap` lines and
   main-thread stack samples (main_stacks.py) and MAIN-GAP-BAR lines on newer heads. Read every sample taken during a
   long gap.
2. Read the code on the main actor during a streamed reply: PhoneModel's token handling, Chat's view updates per token,
   the speech synthesizer path (PhoneStreamVoice / LiteVoice), art frame decoding (AliveAvatar, AmikaFace, full-body
   frames), UserDefaults reads, the governor's callbacks, ScaffoldGate, any synchronous file or SQLite call reached from
   the main actor, and anything holding a lock the model thread also takes.
3. Rank the causes by evidence (stack samples first, code second). For each: file:line, why it blocks, how long by
   the evidence, and the smallest fix that keeps behaviour.
4. Say how to prove a fix: which probe case, which line, what number. If the samples are too coarse, design a better
   probe (signposts, a hang watchdog sampling every 250 ms, as KSCrash's watchdog does) for crash-hunt to add.

## Bars

- Claim only what a log line or code line shows (R-002); mark guesses as guesses.
- Nothing from any real person's phone or crash files; made-up text only.
- Report: ranked causes with evidence, the fix plan, and the proof plan. crash-hunt builds the fixes.
