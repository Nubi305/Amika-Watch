# review-68 (Fable): one-look, the drawing is gone and her approved art is the only look

Review only: change no code, commit nothing, push nothing. Judge claude/v15-one-look, steps 1-4 at 6a48c7b92 first
(against the lead 5ffe331cd); then its merge with claude/v15-batch65 when the lead names the sha.

## Why

R-27806: the person told us to delete the built-in drawn Amika because every update kept showing it instead of their
approved art. R-27807: every release is checked as the person will see it. No release goes out until this is right.
Brief of the work: docs/briefs/one-look.md. The one source: Shared/HerLook.swift, `HerLookSource.now(on:)`
(3D model, else imported art pack, else a glow that is no character).

## Judge

1. **Is the drawing really gone?** Every target that can show her: iPhone Home, Chat, onboarding, Settings, Safe Mode
   (release-qa found the drawing there), notifications, widgets, Lock Screen, StandBy, Live Activity and Dynamic
   Island (old and new), the float window, the Watch app, its first run, Always On, complications and the Watch face,
   CarPlay, Shortcuts snippets, the app icon and launch screen, the Mac companion, screenshots and store images.
   Look for shapes, paths, symbols, emoji and bundled images that make a character, not only the old type names. Does
   lint_one_look catch a new one drawn a different way? Try to get one past it.
2. **Does her approved art really show?** With a pack imported: on every surface, after a relaunch, after an update,
   after replacing a pack, with a pack missing a pose, with a damaged pack, in an extension that can't read the App
   Group (D-606). What does the person see there, and does the app say plainly what to do?
3. **Nothing imported**: the glow is calm, clearly not a character, and there is one obvious way to bring her art in.
4. **Tests not weakened**: AliveBlinkUITests, AliveBodyUITests, ArtProof, Live3D and HomeFullBody were changed. Each
   still proves what it proved before; every new guard fails when it is off. Tests deleted with the drawing: was any of
   them the only cover for behaviour that still exists (mouth timing, care calm, Reduce Motion, VoiceOver label)?
5. **Care**: in a care episode her look is calm on every surface, 3D and art pack alike (R-022).
6. **No regression**: main-thread work per frame, memory with a large pack, widgets' memory limit, crash lint.
7. **Privacy**: her private art is never in the repo, tests, screenshots or logs. The test pack is made up.

## Report

Your FINAL message is the report (send_message to the lead's session is refused): MERGE or NOT YET, MUSTs with
file:line and a way to see each, SHOULDs, a table of guards turned off and the test that failed, what was not measured.
Trial-merge onto the lead's tip and run the gate there; run independent parts of it at the same time.
