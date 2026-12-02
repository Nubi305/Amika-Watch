# Review: voice r4 (claude/v15-voice-b @ 243cb9f, commits after 5beb685)

Independent reviewer (Fable 5.2, separate cloud session, read-only), 2026-12-02. **Verdict: fix** (one restore).

## Blocking

A-B1. AmikaPhone/Services/PhoneAlwaysListening.swift: the commit deletes the iPhone lip-sync alive-b added
(PhoneVoice.startMouth(_:player:), its call before p.play(), both VoiceMouth.shared.stop() calls): the file was written
from the pre-alive version. A trial merge is clean and silently takes the deletion, so when the iPhone speaks her
mouth would not move. Put startMouth back before p.play(), VoiceMouth.shared.stop() when play() fails and in finish(_:)
after the generation guard. (Not merged into the lead.)

## Non-blocking

- A-N1: NB2/NB5 hold in the app's order: 20,000 random say/stop/finish/callback sequences on the real
  PhoneReplyQueue and PlaybackGeneration: 0 violations.
- A-N2: PhoneReplyQueue can start a second loop between the first add and the loop's first next() (not reachable
  while every say/stop is its own main-actor job after the loop's Task); one flag closes it.
- A-N3: ObjectIdentifier read after the hop: a freed player/utterance's address can be reused by the next one, so a
  late callback could end the new playback (model only); read the number in the nonisolated callback.
- A-N4: Stop before the reply arrives still lets the iPhone say it (relay() doesn't check finishedTalks).
- A-N5: renewal and stop are tested in AmikaCore; the renew Task and PhoneVoice are app code (untested); a playback
  that never ends keeps the wake mic deaf until a Stop.
- A-N6: stop() with nothing playing "ends" a playback that never began (harmless).

Tests at 243cb9f: AmikaCore 900; Bridge 1714 passed, 9 skipped; bandit clean; lint_isolation passes on the merge.

## Lead's check of the fix (ff97bcc, merged e12d4d8f)

A-B1: PhoneAlwaysListening.swift again has the six VoiceMouth / startMouth lines (same count as the lead before the
merge), and a new AmikaCore source-scan test (theIPhonesVoiceStillFeedsHerMouth) fails without the startMouth call.
A-N2, A-N3, A-N4 and A-N6 are done with tests in AmikaCore. On the merged lead: AmikaCore 1037 tests pass, the
isolation lint passes, the touched iPhone files parse. Not compiled.
