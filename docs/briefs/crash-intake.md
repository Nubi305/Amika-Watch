# crash-intake: read the person's TestFlight crashes from CI

Branch `claude/v15-crash-intake`, from the lead. Opus builds. Push with `[skip ci]`.

## Why

The person says the app "keeps crashing" on their iPhone (TestFlight build 28, lead 4c259e679, or a later one).
Nothing in the repo can read a crash from their phone: `crash_reports.py` reads simulator `.ips` files on a runner,
and there is no third-party crash SDK (D-188). When a TestFlight app crashes, TestFlight offers to share the crash;
a shared crash reaches App Store Connect, and the App Store Connect API serves it (TestFlight beta feedback crash
submissions and their crash logs). Check the endpoint names and fields in Apple's current API documentation; do not
guess them.

## What to build

1. A way to run it: a `mode=crashes` in `.github/workflows/testflight.yml` (it already holds the App Store Connect key
   as secrets and removes the key file after), or a small workflow of its own that uses the same secrets the same way.
   Manual dispatch only.
2. A script (`.github/scripts/asc_crashes.py`, standard library only, like the other scripts) that lists the newest
   crash submissions for the app (default 10), downloads each crash log and prints, per crash:
   - the build number and the time;
   - the exception type and codes and the termination reason (a memory kill, jetsam, a watchdog, a signal);
   - the crashed thread's frames, the app's own frames first; `crash_reports.py`'s parser can be reused for `.ips`;
   - the tester's comment, if any.
   Each line starts with `TFCRASH-` so the log is searched for it.
3. **The job log is public.** Print nothing that identifies the person or their devices: no email, name, device
   name, UDID, serial, crash reporter key, incident identifier or IP. Print the device model family and the OS version
   only. A test feeds a made-up crash log full of such fields and proves none reach the output. Never upload the
   crash logs as artifacts.
4. Tests with made-up crash logs (`.ips` JSON and the older text form), and with an empty list (`TFCRASH-NONE`).
5. A short `docs/TESTFLIGHT_CRASHES.md`: how the person shares a crash from their iPhone (the prompt TestFlight
   shows after a crash, or TestFlight > Amika > Send Beta Feedback) and how the lead runs the reader.

## Done when

The reader runs on GitHub with the real secrets and prints either the real crashes or `TFCRASH-NONE`, gate exit 0,
tests pass (R-003). Report the run id and what it printed, with no identifiers, as your final message.

Rules: R-002, R-003, R-004 (never force-push), R-2201, D-188 (no third-party crash or analytics SDK). CI logs are
public: never print certificate names, key ids or identifiers. Push only to `claude/v15-crash-intake`.
