# buddies: a second look, as many cute buddies as the person likes

Branch `claude/v15-buddies`, from the lead. Opus builds; a Fable reviewer reads before the merge (R-013). Push with
`[skip ci]`; one Compile (workflow 441901642) per step, only when at most one Compile run is in progress.

## Why

The person asked for "the option of a second look that people will like and kids like ... super cute" (D-27805). The
lead drew 11 original plush-style buddies (cloud, seal, chick, axolotl, fox, jellyfish, dragon, snow, turtle, star
bunny-cat, moon), and the person said: "All of them all cute". So the second look is a **buddy picker**: Amika's own
look stays the default; the person can choose any buddy instead, and switch back any time.

The buddies are original art made with a free local model (FLUX.2 [klein] 4B, Apache-2.0; R-001, D-008). Unlike her
private art (D-009) they ship with the app. Their neutral pictures are in `ArtSource/buddies/<name>/neutral.png`
(512 px). The lead is drawing each buddy's moods and will add them in the same folders: `happy`, `sleepy`,
`excited`, `listening`, `thinking`, `caring`, `blink` (eyes closed) and `talk` (mouth open). Build against the
neutral pictures now; use any mood that exists, and fall back to neutral for any that doesn't.

## What to build (one step each, with tests)

1. **The art in the app, small.** A build step turns `ArtSource/buddies` into app assets: HEIC or WebP, sizes for the
   iPhone, the Watch, widgets and the complication. Keep the **whole set under 6 MB** in the .ipa, measured by
   `check_ipa.py` (ipa-room is getting the .ipa under 180 MB, so don't spend that room).
2. **The picker.** Settings > Her look: "Amika" (the default, her own art) or "A buddy", then a grid of the buddies by
   name. Choosing one changes Home, Chat, notifications with her face (everywhere), widgets, the Watch app, the
   complication and the Mac desk (desk-life). Only her look changes: her name, voice, memory and personality stay hers.
   VoiceOver reads each buddy's name and a short description.
3. **Alive.** Buddies move without video:
   - breathing squash-and-stretch;
   - a gentle bob;
   - a blink (the `blink` picture) every few seconds;
   - `talk` alternating with neutral in time with her voice, using the mouth timing the app already has;
   - moods chosen from her state: listening while they talk, thinking while she writes, happy and excited on good
     news, sleepy at night and in quiet hours, caring in care.
   Respect Reduce Motion. Watch Always-On shows the still neutral picture, dimmed (R-016).
4. **Crisis and care.** When the crisis card is up or she is in care, the buddy shows `caring` or neutral, still and
   calm. Never a playful mood next to the card. Tests prove it.
5. **The Watch and the Mac.** The Watch app and complication use the chosen buddy (sent over the existing link). The
   Mac desk companion walks the buddy with a bob instead of a walk clip.

## Done when

- Picker, art, animation, moods and crisis behaviour have tests.
- UI tests show each surface with a buddy chosen, on the iPhone and the Watch.
- Size measured; gate exit 0; Compile green (R-003); a Fable reviewer says MERGE.

Rules: R-001, R-002, R-003, R-004 (never force-push), R-016, R-019, R-022 (crisis card always works and always calm),
R-024, R-97200, R-2201, D-009 (her private art never in the repo: only the buddies are), D-27805, F-crash-27800 (mark
escaping closures `@Sendable`; no `@MainActor` closure called off the main thread). Push only to `claude/v15-buddies`.
