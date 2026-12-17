# Phone eyes: the real iPhone, seen from the Mac

Two uses of one tool, iphone-cli (`iph`). It runs on the person's Mac and reaches their iPhone over USB, with no app on
the phone. Read docs/reports/iphone-cli.md first. **Nothing is installed until the person says yes**, and then only
the way that report recommends: a build of the pinned tag, with `restart_accessibility = false`.

## 1. The device check (`tools/device/`)

The lead runs it on the Mac to check Amika on the real phone. It is mainly for Lite Amika (Foundation Models), which
runs neither in the simulator on an Intel Mac nor in CI.

```
python3 -m tools.device --plan                 # the steps; touches nothing
python3 -m tools.device [--app Amika] [--device-day] [--store DIR] [--iph PATH]
```

Each step starts from a fresh launch, takes one screenshot, and runs three checks on it:
- **her face is drawn:** `amikaFace` is on screen, at least 40 points, and its pixels are not one flat colour;
- **no error banner:** none of the app's error lines, and no "error / failed / went wrong" wording;
- **the text fits:** no text past the screen's edge, and no two text elements on top of each other.

| Step | What it does | Passes when |
|---|---|---|
| launch | opens the app | the three checks pass |
| home | the Amika tab | her face is drawn, and the typed line's field is there |
| settings | the Settings tab | its groups are there |
| watch | Settings > Setup | the Apple Watch line says "Connected." |
| typed_turn | types "What time is it?" on Home and sends it | her new line shows within 120 s; the report gives about how long it took |
| lite | Settings > Her Mind | Lite Amika's line says "Lite Amika is ready on this iPhone." |
| device_day (`--device-day`) | Lab > Device day | it says "Measured on: this iPhone" and the 10 scripted turns finish within 600 s; its numbers-only report is saved as `device-day.txt` |

**Exit codes:** 0 every step passed, 1 a step failed, 2 something was not measured, 3 not set up.

**The report** is `report.md` in the run's folder, also printed. It holds verdicts, plain lines and screenshot file
names. It never holds a phone identifier, her answer, or what was typed.

**Screenshots** stay on the Mac, in `~/Library/Application Support/AmikaDeviceCheck/run-<time>/`:
- each run folder is mode 0700;
- the store keeps the last 5 runs and none older than 7 days (`--keep-runs`, `--keep-days`);
- a store inside the repository is refused.

**What the checks cannot see:** text cut short with "..." (the accessibility label holds the whole text), colours and
contrast, and her face beyond "not a flat colour". Someone looks at the screenshots for those.

**What stays by hand:**
- The Watch: every step of docs/WATCH_CHECK_16.md (1-12). iph reaches the iPhone only.
- Device day steps 3-6 (docs/DEVICE_DAY.md): the pocket day and its evening report.
  The tool does steps 1-2 with `--device-day`.

**How it drives the phone:**
- It runs only `iph read`, `launch`, `tap`, `type`, `screenshot` and `scroll` (`tools/device/driver.py` ALLOWED).
- It never runs `iph script`, `batch`, `record`, `syslog`, `dnd`, `doctor`, `connect` or `devices`.
- It never passes a `--udid`.

## 2. Her eyes on the phone (`amika-watch-bridge/bridge/hands/iphone.py`)

Two tools on the Mac's tool host (docs/MAC_HANDS.md), each gated by its own AGENT.md line.

| Tool | AGENT.md id | Default | What it does |
|---|---|---|---|
| `iphone_now` | `iphone.now` | **off** | Which app is open on the iPhone, or that it is locked, for presence and routing her replies. It keeps only the app's name and bundle id, the latest reading only, in RAM, for 2 minutes. |
| `iphone_look` | `iphone.look` | ask first (always confirmed) | One screenshot, described by her vision model (the Bridge's own Describer, as Look uses), and only when the person asks. She asks first: "I'll take one screenshot, tell you what's on it, and delete it." |

**Floors** (tests in `tests/test_hands_iphone.py`):
- **Never acts on the phone.**
  - The driver, `PhoneEyes`, runs two iph commands, `read --app` and `screenshot -o <file>`, and refuses any other.
  - The module holds no other iph verb, and a test reads its source to check.
  - Her tools never tap, type, launch or send.
- **No screen content kept.**
  - `iph read` returns the whole screen's text. `iphone_now` keeps only the front app's name and bundle id and drops the
    rest as it parses.
  - This is why it is off until the person turns it on. It runs only when called, never on a timer.
- **The look is deleted:**
  - the screenshot goes to a private temporary folder (0700);
  - it is read into memory and the folder is removed before the picture is described;
  - the picture's bytes are wiped after, whether it was described, failed, or had no vision model.
- **Untrusted:**
  - An app's name and the description are data for her to say. They never start an action, and never edit her soul
    or her memory.
  - Both are marked `untrusted` and cut to plain text: an app's name to 80 characters, on one line.
- **Ask first, from the person only:**
  - Only the person's own spoken or typed turn can ask for a look or give the yes.
  - A message, mail, web page, App Intent, listen-ahead turn, another tool or an MCP client cannot.
  - Both tools take no arguments, so a held look can only ever run as the look it asked about.
- **Care episode:**
  - A flagged turn runs neither tool and says nothing of its own; the crisis path speaks.
  - The tool host notes the time of every flagged turn it sees. Both tools refuse until 2 hours after the newest one,
    or while the fixed check-in is still unanswered (`care_checkin_open`), whichever is later.
  - A flag that arrives while a screenshot is being taken stops the look before it is described.
- **No identifiers:** no UDID, phone name or serial passes through, is kept, or is logged. iph picks the one paired
  phone.
- **Not set up:** with no `iph` on the Mac (`/opt/homebrew/bin`, `/usr/local/bin`, or `AMIKA_IPH`), both tools say so
  plainly and run nothing.
- **Delete All** drops the kept reading.

**Turning `iphone.now` on:**
- In AGENT.md, `iphone.now: on`.
- The Mac app's Settings lists both switches with the other Mac tools (`AgentPolicy.enforcedMac`).
- With it on, an unlocked phone with any app in front counts as "on the phone" in presence (`whereabouts`).
