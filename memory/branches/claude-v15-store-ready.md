---
title: Notes from branch claude/v15-store-ready
type: branch-notes
branch: claude/v15-store-ready
---
# Notes from branch `claude/v15-store-ready`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-89600 Developer tools: compiled in by AMIKA_DEVELOPER_TOOLS, behind About > Developer, off by default
store-ready step 2. The Lab, her two minds' Lab, Debug Info and the Always Listening debug counts (iPhone and Watch) are compiled only with the build setting AMIKA_DEVELOPER_TOOLS=YES (project.yml maps it to the Swift condition of the same name on AmikaPhone and AmikaWatch; default YES). testflight.yml's store_build input passes NO for an App Store build; its rehearsal archive always passes NO; compile.yml builds the iPhone and Watch apps with NO last. Where compiled in, they show only under Settings > About > Developer once the 'Developer tools' switch (UserDefaults amika.developerTools, off by default) is on; on the Watch, a Developer section after About. Moved, not removed: Feedback & My Data to Privacy & Data; the Watch link rows to About > Apple Watch. The About group is titled 'About' (was 'About & Debug'). UI tests that need the tools pass -amika.developerTools YES; -AmikaUITestDeveloperReset clears the switch. lint_store_build.py fails the gate on a tool reached outside #if AMIKA_DEVELOPER_TOOLS. Rejected: hiding the rows at run time only (the code would still ship in a store build).
Why: HIG 3: App Review flags debug screens in a store build; a TestFlight build still needs the Lab

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->
