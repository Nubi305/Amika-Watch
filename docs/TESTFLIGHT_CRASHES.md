# Reading the crashes from TestFlight

When Amika crashes on a TestFlight build, Apple keeps the crash on the iPhone. It reaches us only when it is shared
with App Store Connect; nothing in the app sends it (D-188: no third-party crash or analytics SDK).

## On the iPhone: share the crash

- **Right after a crash:** the next time Amika is opened, TestFlight may ask to share the crash. Tap **Share**, add a
  few words about what was happening (optional), and send.
- **Any time:** open the **TestFlight** app, tap **Amika**, then **Send Beta Feedback**, and choose to include the
  crash. (Settings > Privacy & Security > Analytics & Improvements > Share iPhone Analytics also lets Apple collect
  crashes, but the shared TestFlight crash is the one this reader sees.)

The words written in the comment stay in App Store Connect: the workflows say only that there is one.

## On GitHub: crash-watch (every 6 hours)

`.github/workflows/crash-watch.yml` runs `crash_watch.py` every 6 hours (once it is on the default branch) and by hand.
For each crash shared from TestFlight it:

1. **Reads it** from App Store Connect (`GET /v1/apps/{id}/betaFeedbackCrashSubmissions`, newest first, and each one's
   `GET /v1/betaFeedbackCrashSubmissions/{id}/crashLog`).
2. **Symbolicates** the app's own frames. The build number is the number of the `testflight.yml` run that uploaded it;
   that run's artifacts whose name holds `dSYM` are fetched, and a frame is named from a dSYM only when the dSYM's UUID
   equals the crashed image's UUID (`atos` on a Mac, `llvm-symbolizer` on Linux; Swift names demangled when Swift is
   installed). Named frames end in `[dSYM]`. When no dSYM matches, the line says so and the frame keeps the text of
   Apple's log; an address-only frame is marked `(not symbolicated)`. A guessed symbol is never shown as exact.
3. **Groups** it by signature: the exception type plus the top 3 frames in the app's own images (names without
   offsets or lines; an unsymbolicated frame counts as `Amika+<offset>`). `TFCRASH-SIG` lines give each signature's
   count per build.
4. **Keeps one GitHub issue per signature**, label `crash`. A new signature opens an issue titled with the signature,
   with the frames, builds, counts, device families and OS versions. A known one gets a comment with the new count
   and builds (a closed one is reopened: "It came back"). An open issue closes itself once a newer build has been on
   TestFlight (processed) for 3 days with no crash of that signature from it or any later build.

**Nothing personal** reaches the log or an issue: no tester name or e-mail address, device name, UDID, crash reporter
key, incident identifier, IP, and not the tester's words: only "the tester added a comment". Each issue keeps its own
counts in a hidden marker (the build and time of each crash it counted), so a crash is never counted twice.

Scheduled runs write the issues. A run by hand (Actions > crash-watch > Run workflow) only prints what it would write
unless `issues` is set to `apply`; `off` prints the crashes only.

## By hand from the TestFlight workflow

Actions > **TestFlight** > Run workflow, with **mode** `crashes` (and how many crashes, default 10). Or:

    gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/testflight.yml/dispatches \
      -f ref=<branch> -f 'inputs[mode]=crashes' -f 'inputs[crashes]=10'

It runs the same `crash_watch.py` in dry-run: everything above, printed, with nothing written to GitHub. Each line
starts with `TFCRASH-`: per crash `build=… when=… device=<family> os=…`, the exception, the termination reason, the
crashed thread (the app's own frames first), `symbols:` and `comment:` (whether there is one); then `TFCRASH-SIG` and
`TFCRASH-ISSUE` lines. `TFCRASH-NONE` means no crash has been shared for the app; `TFCRASH-ERROR` says what App Store
Connect or GitHub refused.

`asc_crashes.py` alone is the plain reader (it prints the tester's comment with addresses, numbers and the tester's
name blanked); the workflows run `crash_watch.py`.
