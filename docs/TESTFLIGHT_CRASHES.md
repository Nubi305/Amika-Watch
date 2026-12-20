# Reading the crashes from TestFlight

When Amika crashes on a TestFlight build, Apple keeps the crash on the iPhone. It reaches us only when it is shared
with App Store Connect; nothing in the app sends it (D-188: no third-party crash or analytics SDK).

## On the iPhone: share the crash

- **Right after a crash:** the next time Amika is opened, TestFlight may ask to share the crash. Tap **Share**, add a
  few words about what was happening (optional), and send.
- **Any time:** open the **TestFlight** app, tap **Amika**, then **Send Beta Feedback**, and choose to include the
  crash. (Settings > Privacy & Security > Analytics & Improvements > Share iPhone Analytics also lets Apple collect
  crashes, but the shared TestFlight crash is the one this reader sees.)

Words written in the comment end up in a public GitHub log: addresses, numbers and the tester's own name are blanked
there, but anything else is printed as written.

## On GitHub: run the reader

Actions > **TestFlight** > Run workflow, with **mode** `crashes` (and how many crashes, default 10). Or:

    gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/testflight.yml/dispatches \
      -f ref=<branch> -f 'inputs[mode]=crashes' -f 'inputs[crashes]=10'

The `crashes` job (Linux, about a minute) builds nothing. `asc_crashes.py` asks App Store Connect for the newest
shared crashes (`GET /v1/apps/{id}/betaFeedbackCrashSubmissions`) and each one's log
(`GET /v1/betaFeedbackCrashSubmissions/{id}/crashLog`), and prints, each line starting with `TFCRASH-`:

- `TFCRASH-<n> build=… when=… device=<model> (<family>) os=…`
- the exception type, signal and codes, and the termination reason (a watchdog, a memory kill, a signal);
- the crashed thread's frames, the app's own frames (AmikaPhone, AmikaCore, llama, …) first;
- the tester's comment.

`TFCRASH-NONE` means no crash has been shared for the app; `TFCRASH-ERROR` says what App Store Connect refused.

The log is public, so the reader never asks for the tester's e-mail, never prints a name, a device's name or any
identifier (incident, crash reporter key, UDID, serial, IP), and never saves or uploads the crash logs.
