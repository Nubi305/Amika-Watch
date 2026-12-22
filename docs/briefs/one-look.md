# one-look: delete the built-in drawing; her approved art is the only look, everywhere

Opus builds (R-013). The user, 2026-12-22 (R-27806, which replaces R-015's "drawn vector for now"): "delete that
drawing artwork that we have because you keep giving me the wrong one every time you do an update or some type of new
ability you add the wrong artwork." Build 51's floating window showed the drawn vector body (FloatRenderer.swift falls
back to BodyCanvas when no pack sprites are loaded). Her private art never enters git (D-009); tests use the made-up
test pack only.

## Steps (each gated, R-28900)

1. **Inventory, then one source.** List every place that draws her: Home (AliveBodyView / AliveAvatar), the floating
   window (FloatRenderer), Watch (AmikaFace, its PNG and full-body paths), widgets and Live Activities
   (AmikaLiveActivity.swift), notifications with her face, Lock Screen / StandBy / Dynamic Island, checkup and
   setup screens, the Mac (desk-life). Make one function that picks her look for all of them: her imported 3D model
   if one is imported (live-3d), else her imported art pack (ArtPack / BodySprites / ArtPackDisplay), else a neutral
   placeholder that is NOT a character (a soft glowing circle in her colour, no face, no body) with "Bring her look
   in" (one tap to Import Her Art / Import Her 3D Model). Every surface calls it; nothing else decides.
2. **Delete the drawing.** Remove the built-in drawn character: BodyCanvas's body, the drawn face in AmikaFace, the
   vector scene parts used only for that look, and any bundled default-look images. Keep the life layer (blink,
   breathe, look, talk, motion clips) — it now drives the pack's sprites / the 3D model only. Delete their tests or
   rewrite them against the made-up test pack. The second look (the optional buddies, claude/v15-buddies, not on the
   lead) is a separate choice the person makes and is not part of this deletion.
3. **A guard so it never comes back.** A lint or test that fails if any app, widget, Watch or Mac target draws a
   character from anything but the one source (e.g. no BodyCanvas/drawn-face symbols left; every view that shows her
   takes the source's output). Show it bites.
4. **Proof per surface.** UI tests capture each surface twice — with the made-up test pack, and with nothing imported
   (placeholder) — and print the frames as base64 in the log like the other screenshot tests. Checkup gains a line:
   "Her look: 3D model / art pack vN / not imported" per surface.

## Bars

- No surface shows a drawn character, ever; each surface shows the same look as Home.
- Crisis surfaces (card, check-in, care) unchanged in behaviour and contrast.
- Watch size and memory not worse; widget extension memory limit respected (measure in the Compile log).
- R-024, R-97200, lint_crash 0, full gate, one Compile per step. Coordinate: float is redoing its window's framing
  and status line on top of your source; tell it (through the lead, in your final message) the function name.
