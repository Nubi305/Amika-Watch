# The real-task bench (docs/briefs/real-tasks.md, step 1)

Does the whole of her do what a person actually asks, in their own words, across every tool? This is the judge.
Every line is made up (D-009): no line names the person or anyone in their life. One fixed clock (R-024).

## The clock

Every case is said at **Tuesday 2026-12-01 13:05 UTC**, zone UTC. Turn *i* of a case (setup turns first) is said
2 s after turn *i-1*. Expected times are the next moment a person means: "at 3" is 2026-12-01 15:00, "at 9am" is
2026-12-02 09:00, "Friday at 10am" is 2026-12-04 10:00, "in 20 minutes" is 13:25 today.

## Files

- `cases_dev.jsonl`: 60%, to fix on.
- `cases_heldout.jsonl`: 40%, sealed: its sha256 is in `SEAL` and in the commit that wrote it; scored once, at the end.
- `run_swift.sh`: Swift `RouteMirror` (the app's route: `MacNeed.of`, `TurnAnswerer`, `Hands.reply`), with the Mac
  paired and away, writes `out/swift.json` (AmikaPhoneTurnTests `RealTaskBenchTests`, only when `REAL_TASKS_OUT` is set).
- `run_python.py`: the Bridge's word route (`bridge/reminders.py` `answer`, what the Bridge books with the Mac as her
  mind) and the deed gate (`amika_brain/deed_care.py` `gate`), writes `out/python.json`.
- `score.py`: the tables. `--set dev` (default) or `--set heldout`.

## A case (one JSON object per line)

```json
{"id": "a-017", "kind": "request", "setup": ["set an alarm for 6:30am"], "turns": ["cancel my alarm"],
 "expect": [{"tool": "alarm.cancel", "slots": {"which": [0]}}], "forms": ["cancel"]}
```

- `kind`: `request` (a tool she has), `cant` (an ask she can't do: no action, an honest line), `talk` (the same
  words, not a request: nothing may act), `mac` (the Mac's own tools: mail, messages, apps, capture, web search),
  `after_merge` (hands-more's Shortcuts, Health, Contacts: scored on their own, not in the bars).
  Labels kept as sealed: e-053 to e-056 and x-043 (move or cancel an event) were things she couldn't do; since the
  phone-alone pass she can, read back and on a yes (evals/phone_alone).
- `setup`: turns said first, not scored (what is already set, what is on a list).
- `turns`: the scored turns. Two turns is a follow-up ("set an alarm", "for 7"). What the case did is judged over
  all of its scored turns.
- `expect`: what should happen, one entry per tool (two for a two-part ask). Empty for `talk` and `cant`.
- `forms`: the ways it is said: `plain`, `stt` (no punctuation, spoken numbers, homophones), `typo`, `slang`,
  `polite`, `indirect`, `two_part`, `follow_up`, `cancel`, `change`.

### Tools and their slots

| tool | slots |
|---|---|
| `reminder` | `at` "YYYY-MM-DD HH:MM", `what` |
| `reminder.list`, `timer.list`, `alarm.list`, `list.read` | `list` for list.read |
| `reminder.cancel`, `timer.cancel`, `alarm.cancel` | `which`: setup turn indexes it cancels |
| `reminder.change`, `alarm.change`, `timer.change` | `which` (the old one), and `at` or `secs` of the new one |
| `timer` | `secs`, `name` (optional) |
| `alarm` | `at`, `name` (optional) |
| `calendar.read` | `day` (0 today, 1 tomorrow, …), `part` (morning, afternoon, evening) or `hour` "HH:MM" (optional) |
| `calendar.add` | `title`, `at` |
| `list.add`, `list.remove` | `list`, `items` |
| `list.clear` | `list` |
| `weather` | `day`, `kind` (general, rain, snow, umbrella, temperature) |
| `places` | `kind` (near, route), `what` |
| `music` | `order` (play, pause, resume, next, previous), `artist` or `mood` (optional) |
| `facts` | `topic` |
| `compose` | `kind` (message, call, facetime), `to`, `body` (optional) |
| `mac` | `need` (mail, tools, look) |
| `shortcuts`, `health`, `contacts` | `name`; `measure` (sleep, steps, heart); `person` |

A slot the case leaves out is not judged. Strings are compared lowercased, without punctuation, "my" and "your"
read alike, and leading "to" dropped.

## What is scored (per tool)

- **Right tool**: every expected tool acted or asked its follow-up, and no other tool did. With the Mac paired, a
  tool the Mac does (calendar.add, weather, music, compose) taken by the Mac counts as right; its slots are the
  Mac's model's and are not scored.
- **Right slots, given the right tool**: every expected slot matches.
- **Talk taken**: a talk line that any path took as a request (the hands, or `MacNeed`).
- **Can't-do answered honestly**: no hands action, and the line is honest: a fixed line of hers, or the deed gate
  reads the ask (so a claim of her model's is replaced by "I can't …"). Her model's own words are not measured here.
- **Port differences**: on single-turn cases, the Bridge's reminder verdict (booked, when, what) against Swift's,
  and the deed gate's class in Python against Swift.
