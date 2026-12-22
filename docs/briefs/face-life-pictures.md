# face-life: the pictures wanted, most useful first

For the lead, who draws them from her approved art one at a time after the person's verdict (D-009: none of it
reaches this branch; the tests use flat-colour blocks). Each is a layer state of `art/MANIFEST.md`'s schema. A pack
that lacks one shows the fallback; a feeling takes its fuller look only when the picture it stands on is there,
otherwise it keeps the look it had before face-life, whole (`FeltFace.fuller`, docs/ALIVE.md "Feelings that
breathe"). Left and right are hers on screen: `look_left` is toward the viewer's left.

| # | layer | state | what it must show | used by | until drawn |
|---|---|---|---|---|---|
| 1 | mouth | `frown` | closed, corners turned down a little; no pout | sad, tearful; her mouth between sad words | the base (her resting smile) |
| 2 | brows | `sad` | inner ends raised | sad, tearful, and 2.5 s after | none |
| 3 | eyes | `look_left`, `look_right` | open lids as in `open`; iris and highlight moved to that side | every glance past 0.22 of her gaze range; shy (right), sulky (left); step 3 | open |
| 4 | mouth | `small_smile` | closed, corners just up; smaller than `smile` | her rest mouth when her mood is fine; what stays after a smiling feeling; tender, shy; the end of surprise | `smile` |
| 5 | eyes | `soft` | open, lower lid raised a little: a smile in the eyes. Not half shut | smile, happy, laughing between her shut-eye smiles; tender; teasing | open |
| 6 | blush | `on` | cheeks | shy, tender, laughing, delighted, teasing | none |
| 7 | brows | `raised` | both up | surprised, laughing, the start of delight | none |
| 8 | eyes | `look_down` | eyes lowered, upper lids following | sad; idle looks down | open |
| 9 | mouth | `laugh` | open and wide, upper teeth | laughing; the first 1.2 s of delight | `smile` |
| 10 | brows | `cross` | inner ends down | cross, sulky | none |
| 11 | eyes | `wide` | wider than `surprised`, whole iris clear of the lids | the first 0.55 s of delight | `surprised`, else open |
| 12 | mouth | `pout` | closed, pushed forward, small | sulky (`jealous`) | closed (the base) |
| 13 | mouth, brows | `smirk`, `one_up` | one corner up; her left brow up | teasing (`playful`) | `smile`; none |
| 14 | eyes | `tears` | open, wet, tears held at the lower lid | tearful (`very_sad`, `tearful`) | open (never half shut: over her resting smile that reads smug) |

The packs out on 2026-12-22 have no brows or blush pictures and `frown` with no file: over them sad and tearful
never change her eyes and never add a smile (`overThePacksOutTodaySadKeepsHerEyesOpen`). A state with
`"file": null` is the base, not a drawing: `AliveManifest.faceSet` leaves it out.
