# The suites on another day

Two scripts to run before a release. They run the fixture checks and test suites as if it were another day.
A fixture or test that passes today and fails on another day depends on the date or the time zone.

| Script | What it moves | Runs |
|---|---|---|
| `run_zones.sh [OUT]` | `TZ` only: UTC, Pacific/Kiritimati (UTC+14), Etc/GMT+12 (UTC-12) and America/Los_Angeles. The local date then differs from UTC's. | The four fixture checks (`gen_brain_swift`, `record_parity`, `record_turns` and `record_backstop_parity`, all with `--check`), the amika-brain pytest, the amika-phone-turn build, the evals pytest, the tools pytest and AmikaCore `swift test`. |
| `run_days.sh [OUT]` | Python's wall clock, through `clockshift/sitecustomize.py`: +0 (the control), +1 day, +7 days, +45 days (from early December this crosses a month end and a year end) and the next Friday at 23:57 local time. | The same, minus Swift. |

Each script prints one line per suite and zone (or shift). The logs are in `OUT/<suite>.<zone or shift>.log`.

To read the results:
- For `run_zones.sh`, the swift line's exit code is grep's. Read the `✘` lines in its log.
- For `run_days.sh`, compare each shift's lines with the shift-0 lines. The control also runs through the shim, so a failure that shows up at shift 0 comes from the shim, not from the code under test.

## Limits
- **The clock moves for Python only.**
  - Foundation's `Date()` cannot be moved from outside the process. libfaketime would do it, but installing it was refused in this container, and these scripts do not work around that.
  - So the Swift tests, and the amika-phone-turn binary that the evals start, still run on today. Anything that needs the Python and Swift clocks to agree under a shift is **not measured**.
- **What the shim does.**
  - It shifts `time.time` and `time.time_ns`.
  - It shifts the forms of `localtime`, `gmtime`, `ctime` and `strftime` that are called with no time argument.
  - It shifts `datetime.now`, `today`, `utcnow` and `date.today`.
  - It does not move monotonic clocks, file times or SQLite's `CURRENT_TIMESTAMP`.
  - A `datetime` built by C code outside the patched classes is not an instance of the patched name.
- **The proper fix: one clock per language.**
  - Each language would read one clock offset in one place: `AMIKA_CLOCK_OFFSET` in seconds, test builds only.
  - In Python, that is a `amika_brain.clock.now()`. It would replace the default `clock=time.time` in `MemoryStore`, `clock=datetime.now` in `ollama.py` and `datetime.now()` in `brain.py`.
  - In Swift, that is an `AmikaClock.now` used wherever the code calls `Date()`.
  - That change is the owners' to make. The list of sites is in the parity-guard report (F-parity notes).
