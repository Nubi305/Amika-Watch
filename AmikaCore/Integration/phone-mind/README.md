# phone-pocket <-> phone-mind: files for the merge

These two files name phone-mind's types (`MindGovernor`, `MindCompute`, `MindThermal`, its test engine
`RecordingMindEngine`). Those are not on `claude/v15-phone-pocket`, so the files sit here, outside the build. When
the two branches meet, move them in:

    git mv AmikaCore/Integration/phone-mind/PocketMindGovernor.swift AmikaCore/Sources/AmikaCore/
    git mv AmikaCore/Integration/phone-mind/PocketMindGovernorTests.swift AmikaCore/Tests/AmikaCoreTests/
    git rm AmikaCore/Integration/phone-mind/README.md

Checked on 2026-12-05 in a local merge of `claude/v15-phone-pocket` (the adapter, uncommitted then, now in the
same commit as this file) with `origin/claude/v15-phone-mind` at 5692162. That merge was never pushed. There,
`swift test` in AmikaCore passed with 1566 tests in 254 suites, the 5 in "Pocket: the adapter on phone-mind's
MindGovernor" among them.

The merge's one code conflict is in `AmikaPhone/Models/PhoneModel.swift` `wipeThisPhone`. Each branch added one line
at the same place; keep both:

        PhonePocket.shared.deleteAll()  // the Lab's pocket day stops now, in memory too (its key goes with the sweep)
        PhoneMindFiles.deleteAll()  // her prefix state (DeleteAll.Store.mindState)

Once both are in, the iPhone wires them in PhonePocket (not done here: the app has no MindGovernor on this branch).
`PocketMindAdapter(governor: <PhoneMind's governor>)` becomes the PocketMindHost; `adapter.backends(liteAvailable:)`
and `adapter.modelBytes` feed `PhonePocket.conditions`; ProcessInfo's thermal changes go to `adapter.setThermal`.
