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

## On the iPhone alone: the crash file itself

iOS also keeps crash reports on the iPhone as files (these steps were not checked on a device here):

1. **Settings > Privacy & Security > Analytics & Improvements > Analytics Data.**
2. Find the entries whose names start with **Amika** (and `JetsamEvent` for a memory kill: iOS ended her for memory;
   that file lists other apps too, so send it only if you are happy to).
3. Open one, tap **Share** and send it, for example save it to Files or AirDrop it.

**The Watch:** a crash of Amika on the Apple Watch appears in the same list on the paired iPhone (not checked here on a real Watch).

The file holds the iPhone's details (its name, identifiers), so share it with the person running the reader, not
publicly. The reader prints none of them.

## At the Mac with the iPhone on USB: every report at once

`pymobiledevice3 crash pull ./crashes` copies every crash report from a connected iPhone into a folder. It is a
separate, GPL-3.0 tool: run it as it is, never copy its code into this project, and **ask the person before
installing anything on their Mac** (it is installed with `pip`; nothing here installs it).

Then, with the dSYMs of the build if you have them (an Xcode archive's `dSYMs` folder, or a TestFlight run's dSYM
artifact unzipped):

    python3 .github/scripts/asc_crashes.py --dir ./crashes --dsym ./dSYMs

It reads every report in the folder (`.ips` and Jetsam memory reports, the older `.crash` text, MetricKit's JSON and
KSCrash's JSON, which crash-shield's report carries), keeps the app's own (another app's report is skipped, unnamed),
symbolicates them as crash-watch does and prints the same `TFCRASH-` lines and `TFCRASH-SIG` signatures. It sends
nothing anywhere and never prints a file's name (a name can hold the iPhone's name).

## On GitHub: crash-watch (every 6 hours)

`.github/workflows/crash-watch.yml` runs `crash_watch.py` every 6 hours (once it is on the default branch) and by hand.
For each crash shared from TestFlight it:

1. **Reads it** from App Store Connect (`GET /v1/apps/{id}/betaFeedbackCrashSubmissions`, newest first, and each one's
   `GET /v1/betaFeedbackCrashSubmissions/{id}/crashLog`).
2. **Symbolicates** the app's own frames. The build number is the number of the `testflight.yml` run that uploaded it;
   that run's artifacts whose name holds `dSYM` are fetched, and a frame is named from a dSYM only when the dSYM's UUID
   equals the crashed image's UUID (`atos` on a Mac, `llvm-symbolizer` on Linux; Swift names demangled when Swift is
   installed). Named frames end in `[dSYM]`. When no dSYM matches, the line says "symbols approximate" and the frame keeps
   the text of Apple's log, and the issue says **Symbols approximate** at its top (it stays said once seen); an
   address-only frame is marked `(not symbolicated)`. A guessed symbol is never shown as exact.
3. **Groups** it by signature: the exception type plus the top 3 frames in the app's own images (names without
   offsets or lines; an unsymbolicated frame counts as `Amika+<offset>`). Each signature gets a **kind**, which leads
   the issue's title: `Swift isolation trap` (`dispatch_assert_queue_fail` with `swift_task_isCurrentExecutor`),
   `memory kill` (a Jetsam report: no stack, said so), `watchdog` (`0x8badf00d`), `bad access` (`EXC_BAD_ACCESS`),
   `Swift runtime failure` (`EXC_BREAKPOINT` in `swift_runtimeFailure`, `assertionFailure`, `fatalError`),
   `C++/ObjC exception`, or `other`. `TFCRASH-SIG` lines give each signature's kind and count per build.
4. **Keeps one GitHub issue per signature**, label `crash`. A new signature opens an issue titled `[kind] signature`.
   The issue holds **only** the signature, its kind, the crashed thread's top frames, each build with its version and
   count, the total, the first and last **day** (never a time of day), and the device model families with their
   OS version (`IPHONE iOS 27.2.1`), needed to reproduce, nothing finer. A known signature gets a comment with the
   new count and builds (a closed one is reopened: "It came back"). An open issue closes itself once a newer build has
   been on TestFlight (processed) for 3 days with no crash of that signature from it or any later build.
   A run opens **at most 3** new issues; any further new signatures are named in the log (`TFCRASH-ISSUE held`) and
   open on a later run. Only issues the workflow itself wrote (`github-actions[bot]`) are read as crash-watch's, and
   their hidden state is checked for its shape when read.

**Nothing from the device** reaches an issue: no incident id, vendor or device id, team id, cohort id, UDID, serial,
crash reporter key, IP, tester name or e-mail address, device name, and not the tester's words. **No free text from
the crash log** reaches the log or an issue either: each printed field must have its own shape (an exception type, a
signal, codes, an OS version, an image name, a frame's symbol, which must read as a code name), or it is replaced;
a termination reason prints its namespace and code only; an exception's message (where `fatalError` and NSException
text land), the system's info lines and a queue's name are never printed. The job's log (also the run's summary) is
public too and gets the same scrub as an issue (each crash's day, never its time). Beyond
the reader's scrub, it blanks anything shaped like a team id or serial (either case, with dashes, next to `_`), any
opaque id of 12 characters or more, a UUID with underscores or split across lines, a short IPv6 address, a phone
number, a home folder's name and any time of day (09:41, 9:41 AM, 09.41.27, 20261219T094127Z, epoch seconds). Each
issue keeps its counts in a hidden marker: build numbers, versions, days and a hash of each crash's App Store Connect
submission id (so a crash is never counted twice, and the hash holds no time to try back). `test_crash_public.py`
plants a made-up sentence, device name and clock time in every free-text field of each format and checks none
reaches the log, the summary or an issue; `test_crash_formats.py` does the same for made-up identifiers. A crash log
in a shape no reader expects is skipped and counted (`TFCRASH-SKIPPED`); the others are still read.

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

`asc_crashes.py` alone is the plain reader (the same fields, and only whether the tester added a comment, never its
words); the workflows run `crash_watch.py`. The `crashes` mode has its own concurrency group, so it never waits on an
upload.
