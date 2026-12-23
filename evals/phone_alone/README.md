# What she does with only the iPhone

`asks_40.jsonl`: 40 made-up asks (D-009) for the skills that need no Mac: 34 orders and 6 talk look-alikes. They were
written and sealed (`SEAL`, sha256) in a commit of their own, before the code that answers the new ones. The same
session wrote them and the code, so they show what works, not how often a real person is understood.

`PhoneAloneAsksTests` sends each through the app's route (`RouteMirror`, no Mac ever paired) on a fixed clock
(2026-12-01 13:05 UTC) with a made-up week of events. An ask is right only when all of it is: the action, what it was
done to and the time. A talk line is right only when the hands do nothing.

| Code | Right of 40 |
| --- | --- |
| Before this pass (`fe5f4175b`) | 29 |
| First scored run | 39 (missed p05, "push my alarm back to 7:30") |
| After reading "back", "forward", "up" and "out" before "to" | 40 |

The 40 are no longer unseen after that fix: a new count needs new asks.

Not measured here: speech recognition, a real calendar or address book, Apple Home (its own catalog of their things),
and what each iPhone service answers.

    PHONE_ALONE_OUT=/tmp/asks.txt swift test --filter PhoneAloneAsksTests   # in AmikaCore/
