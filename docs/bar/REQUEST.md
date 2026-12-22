# Bar probe request

A push that changes this file, without `[skip ci]`, starts `.github/workflows/bar-probe.yml` on `claude/v15-bar-fix`
(bar-fix step 1: her mind's download on the simulator).
- step 1: build 47's Release products (run 50885508426), and a probe app with default and background sessions
- step 2: the same build 47, signed ad hoc: does her mind come down, pause and resume?
- step 2: this branch's Amika signed by xcodebuild: does her mind come down, pause and resume?
- step 3: the same, asked again (GitHub gave run 50963490380 no Mac), with Stop, a new message and the background on the signed build
- step 2 again: a resumed download is kept, not fetched twice: one start in the app's log after the pause
- bar-fix steps 2 and 3 (5705f0f, gate exit 0): one pause and resume judged by the app's own events and the row; replies end at a turn marker
- bar-fix step 3 (b7ed8a1, gate exit 0): Stop during the load, during the prompt read and mid-reply; each answer a new bubble, not the one before again
- batch67 (984c5df71, focused tests exit 0, iPhone and Watch build on the Mac green one join earlier): the download, Stop, a new message and the background on the joined draft with the help-line fix
