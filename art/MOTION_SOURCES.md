# Motion clip sources

**No motion clip file is in this repository, and none ships in the apps.** Step 3 of `docs/briefs/motion-clips.md`
judged the clips below. The pictures and videos in `docs/reports/motion-clips/` show them on the script-made test
humanoid only. A clip that goes in later is added here with the hash of the file made from it, and to
`docs/THIRD_PARTY.md`.

## Judged on 2026-12-22

- **Read from:** https://github.com/zeekk0/opensakura, commit `c6fdb0ef26ff0225dda361c21bb73bcf9ef41522`,
  `web/assets/clips/`. Skeleton-only GLB files. OpenSakura's avatar was not copied or used.
- **License:** CC0 1.0 Universal, by that folder's own `LICENSE.txt`, for the clips, their edits and the hand-keyed
  overlays. The rest of that repository has its own licenses; nothing else was taken from it.
- **Original authors**, as that file names them: Quaternius (Universal Animation Library, Standard, "UAL1") and Kay
  Lousberg (KayKit Character Animations 1.1, free tier), both CC0. The authors' own download pages could not be opened
  from the session that judged these (the network refused quaternius.com, opengameart.org and kaylousberg.itch.io), so
  their licenses are taken from OpenSakura's quotation of them.

| clip | made from | sha256 |
|---|---|---|
| Idle.glb | UAL1 Idle_Loop | `df5cafb0dbdde26ac06a69e878a3f6439e8c805a3bd640faeae1d5ad889d629d` |
| Talk.glb | UAL1 Idle_Talking_Loop | `b97a4bba74fc6dac2be180046bbb0460937fa58e5f3e5f3e3b18d5fd81e5d011` |
| Wave.glb | KayKit Waving | `f08a7e1310970d4056d7878c7b882d57d9755b3aba1e7a4344a84184b20b4cd2` |
| WaveSmall.glb | UAL1 Idle_Loop + overlay keyed for OpenSakura | `9fe2f8419315a6eaabd1dd2e37fa8ceb481dbb35b0db2e0815a4471784235188` |
| Laugh.glb | UAL1 Idle_Loop + overlay keyed for OpenSakura | `1504a508f2d2e6aebc65d6601846871c5fb1124bec47f15348cf85c9e6a63e3f` |
| Think.glb | UAL1 Idle_Loop + overlay keyed for OpenSakura | `f980d8f3f73d667cbcd3d4dead9909c5c115c4e462dbec0070e845b4364836ce` |

**Fitted by** `tools/live3d/motion_import.py` (retarget, posture, loop, planted feet, hand to face), **judged by**
`tools/live3d/motion_judge.py`.
