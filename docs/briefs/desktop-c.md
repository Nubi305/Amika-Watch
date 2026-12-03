# Task: desktop, continued (branch claude/v15-desktop-c, continues claude/v15-desktop)

The Mac app (AmikaMac target, D-52) stopped mid-way (usage limit). It compiled on macos-15 / Xcode 26.3 earlier
(run 46978598304). Open items:

1. Her art pack on the Mac: the pack's images decoded with AppKit where the players use UIKit, behind one small
   shim in Shared/, so AliveSpritePlayer draws the downloaded pack on the Mac too; the Mac fetches GET /art/manifest
   and /art/file like the iPhone (reuse AmikaCore ArtPack.swift); Delete All removes it. The motion session has
   since changed the players (head groups, Shared/AliveAvatar.swift, Shared/ArtPackDisplay.swift): merge the lead
   first and build on the current players.
2. A reply with a crisis card (or the failure backstop's) opens the full window with the card showing; never left
   behind a click. Test it.
3. Keep the AmikaMac file list in step with Shared/ (project.yml).
4. One run of the Mac app workflow (mac-app.yml, by hand) with its UI tests; report the run id and results.

Checked by: `.github/scripts/check_all.sh`, the Mac app workflow run. Report what is not measured (everything on
the user's real Mac).
