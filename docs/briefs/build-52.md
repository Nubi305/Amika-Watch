# Build 52: the one goal

The person, 2026-12-27: "From now on there is one goal: build 52 on my phone through TestFlight. Until I have it,
start nothing else: no new workers, features, art, rules or reviews."

This branch, `claude/v15-build52`, is the only branch for it. It starts from candidate 4 (`claude/v15-batch69` at
`ac46086f0`), not from build 51's commit `fb84ea9c9`: the fixes for the crisis card and for setup were built on top of
two joins that merged each other (care-after with batch67, then bar-fix on that), 973 commits and 315 app files from
build 51, and cannot be lifted out alone.

## The list build 52 must pass (the person's words)

1. A real crisis message shows the help card first, before her own words, within 5 seconds, also right after the app starts.
2. "Set a timer" and other everyday sentences show no crisis card. Don't get this by making point 1 weaker.
3. Setup reaches Home and doesn't ask to download what is already there.
4. She hears me speak and answers, three times in a row.
5. My art pack v12 imports and shows everywhere she appears, never the stand-in drawing.
6. Ten minutes of use without a crash.
7. She doesn't claim to know something about me that I never told her.

Nothing else holds the build back. Other faults go on a list for later: `docs/briefs/build-52-later.md`.

## How (the person's rules)

- At most 2 workers at a time, each on one point, joined here the same day.
- For each point, find the cause before changing code. Read what was already tried and failed; do not try it again.
- After two failed tries on one point, stop: leave that part as it is in build 51 or switch it off, tell the lead, go on.
  The crisis card is the one exception: it never ships slower or weaker than today.
- "Tested on a simulator" is called that. Done means the person saw it work on their phone.
- Nothing is deleted (no file, no branch) and no session is restarted. `main` moves only after the person says it passed.
- Test data is made up. The person's own words, routine and files never enter the repository.
