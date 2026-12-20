# Brief: first-day QA (test everything a new person does on day one, iPhone and Watch, no Mac)

## Why

The person installed Amika from TestFlight (builds 23, 26) and says she "isn't really working". They asked to test
everything. Today they saw:
- the stand-in art;
- her mind stuck at 0% of 2.5 GB on cellular;
- the Watch app not installed.
They're on the phone alone, with no Mac. Your job is to find every failure a real person meets on day one, with
evidence, before they do.

## What to test

Use made-up data only (D-009, R-024). The real phone isn't reachable from CI. Write
`AmikaPhoneUITests/FirstDayUITests.swift` (and Watch UI tests where the Watch job runs them) that walk a FRESH install
with no Mac paired, and run them through Compile probes (docs/compile/REQUEST.md, workflow 441901642, at most one
Compile at a time). Each step takes a screenshot (base64 in the log, as the other probes do) and asserts what a person
needs:

1. Launch, then every setup step in order: greeting, helpline country, notifications, microphone, Watch,
   her mind's download, the end. Each step can be finished or skipped. No dead end, no step that waits forever without
   saying why.
2. Her first reply with no Mac and no mind file: a typed "hi" gets an answer, or one plain line saying what is missing
   and how to fix it. Note what the simulator can't do (Apple Intelligence) and what the code does in that case.
3. A typed crisis line gets the card and the numbers first, with nothing else in front (R-2200).
4. Her look: Settings → Appearance → Import Her Art with a made-up pack from the test fixtures. The stand-in is
   replaced.
5. Everyday asks, each typed:
   - "remind me to drink water in 10 minutes";
   - "set a timer for 5 minutes";
   - "add milk to my list";
   - "what's on my calendar today";
   - "remind me to call Jo when I get home".
   For each: what she says, what was booked, and that permission prompts appear only when needed.
6. Settings: every row opens, every switch flips and stays, and Delete All works and leaves a fresh app.
7. Accessibility: the app's audits at the default size and at the largest size, light and dark, on each screen you
   visit.
8. The Watch, where the CI Watch job can run it: launch, Talk button, a typed or dictated turn routed to the iPhone, the
   honest "iPhone not reachable" state.

## Rules

- Find, don't fix. Write the tests and run them. Each failure gets: the screen, the step, the screenshot (described,
  never posted outside the log), the expected and actual result, and the file:line you think is at fault. Fix only the
  tests themselves.
- A test that can't run on the simulator says why, and that check moves to the real-device list.
- No real dates (R-024). Waits poll, bounded at 600 s (R-97200). They/them in comments (R-2201). Free models only
  (R-001).
- Push only to claude/v15-first-day-qa. Commit subject = the step + the gate exit (R-28900). Gate with
  `bash .github/scripts/check_all.sh` before every push.

## Report

Final message:
- the failures, ranked by how badly they hurt a new person's first hour;
- what passed;
- the real-device list for the lead's walk with the phone plugged into the Mac (tools/device on claude/v15-phone-eyes,
  iph);
- the Compile run ids.
