# Task: art-proof (branch claude/v15-art-proof)

Show on GitHub's macOS runner that an app on a simulator gets Amika's art pack from a real Bridge and draws it, then
that a whole first evening works there. Nobody has seen either: every link has unit tests only.

## Stage 1: her art from the Mac, on a simulator

The path (docs/ALIVE.md "Art from your PC", art/MANIFEST.md): the Bridge serves a pack (ART_PACK_DIR, GET
/art/manifest, GET /art/file/{target}/{name}); the iPhone downloads and checks it (AmikaPhone/Services/ArtPackSync.swift,
AmikaCore ArtPack.swift) and draws it (Shared/ArtPackDisplay.swift, Shared/AliveAvatar.swift); the Watch gets its size
over Watch Connectivity (AmikaWatch/Services/ArtPackReceiver.swift).

1. A made-up art pack built by a script in the repository: shapes drawn in code, clearly not the drawn fallback face,
   with different eye and mouth layers, all 8 targets, valid amika-alive/1. Never a real image (D-009).
2. A workflow started by hand only (workflow_dispatch; ci.yml's macOS gates stay as they are) on macos-15 / Xcode 26.3:
   build the pack, start the real Bridge (mock brain, a made-up key) with ART_PACK_DIR, build the iPhone app, launch
   it on a simulator pointed at that Bridge (-AmikaUITestBridge), wait for the pack, and check in a UI test that Home
   shows the pack's art. The check must be able to fail: show it seeing the drawn face when the Bridge has no pack.
3. On that art: the eyes blink and the mouth moves while she talks (AmikaPhoneUITests/AliveBlinkCheck.swift's method).
4. The Watch: place the pack's Watch size where ArtPackReceiver would have put it (a UI-test-only way), then the same
   check on the Watch simulator. The iPhone-to-Watch transfer itself stays "not measured".
5. Delete All on the simulator: the drawn face is back.

## Stage 2: her first evening, rehearsed

On the same runner, after stage 1 works: set her up the way the user will (setup-mac.sh for real, Ollama with
gemma3:4b, her brain from amika-brain, the Bridge live), pair the iPhone simulator through the app's own pairing
(docs/V15_DESIGN.md section 4), then in a UI test: type a message and see her own reply (not a fallback line) arrive
streamed in Chat; ask "are you an AI?" and see that she does not deny it; type a made-up plain crisis sentence and
see the crisis card beside her line (docs/DECISIONS.md D-68); hear that audio was produced (bytes, not ears).
Report the time from Send to the first word and to the end of the reply.

## Files you own

New files only, plus fixes: .github/workflows/art-proof.yml, .github/scripts/ for the pack builder and helpers,
new UI test files under AmikaPhoneUITests/ and AmikaWatchUITests/, UI-test-only hooks behind launch arguments.
App code you must fix to make the path work: fix it with a test and list each fix in your report.

## How it is checked

- Your workflow's run ids, read with `python3 .github/scripts/ci_summary.py --run <id>`; screenshots in the job log
  between SCREENSHOT-BEGIN/END as ci.yml prints them.
- Before each push: AmikaCore `swift test`, amika-watch-bridge pytest, `.github/scripts` pytest, bandit as ci.yml
  runs it, .github/scripts/lint_isolation.py, `swiftc -parse` on app files you touched.
- Final report: what each stage showed (run id), what was broken and fixed, what is not measured.
