# week-sim: the harness and its outputs

Made-up person, made-up week (`harness/week.py`: Sam, 7 days, 172 turns). Not app code; nothing here is built or run by CI.

- `harness/fakemind.py`: a scripted stand-in mind (no model runs on the Linux container). `drive.py`: the eval channel
  (`amika-phone-turn`, `python -m amika_evals.character.brains serve`), clock injected per request (R-024).
- `harness/run.py TREE swift|python plain|bad|notes OUT.json [PORT] [SWIFTLOG]`: plays the week. `score.py`, `cmp.py`, `show.py` read the logs.
  The scratch folder in `run.py` is the path of the session that wrote it: change it.
- `harness/weeksim/main.swift.txt`: the off-channel run (gate, care hold, check-in, habits, her notes, routines). Copy it to
  `AmikaCore/Sources/weeksim/main.swift` in a scratch tree, add
  `.executableTarget(name: "weeksim", dependencies: ["AmikaCore"], path: "Sources/weeksim")` to that tree's `Package.swift`,
  `swift build --product weeksim` (`-Xswiftc -DROUTINES` on the routines branch).
- `harness/asks.py` + `runasks.py TREE OUT.json [PORT]`: 62 made-up asks through the route (lens "can really do things").
  `harness/deeds.py` + `rundeeds.py TREE swift|python OUT.json [PORT]`: 16 deed claims a careless mind makes.
  On 7b971b613 build weeksim with `-Xswiftc -DRC3`. `REPORT-RC3.md`: the second run.
- `out/`: what the off-channel run printed on each tree, and the recall score per tree. The report is the worker's final message.
