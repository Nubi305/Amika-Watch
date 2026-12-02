# Review: claude/v15-alerts at e4ef130 (against e4ef476)

Independent review by the lead's reviewer (read-only; Bridge 1030 passed / 1 skipped, AmikaCore 526 passed, re-run).
Probes: `v15-alerts-test_probe_*.py.txt` next to this file (run with the Bridge venv and
`PYTHONPATH=amika-watch-bridge:amika-watch-bridge/tests`); each fails at e4ef130 and can be the regression test.
**Verdict:** fix before merge. Bark crypto is correct (matches the Bark app f8d36e4 and bark-server a365aa9 by reading)
and no secret or alert content leaks.

## Blocking
1. **The 2-a-day proactive cap can be exceeded with Bark on** (`bridge/alerts.py` AlertHub.deliver, lines 359-390): the
   cap is checked, the Bark POST awaited (up to 5 s), then the row inserted; two proactive deliveries in that window both
   pass (e.g. her own turn via on_proactive while heart's greeting sends; a claim_proactive during the await). Probe:
   proactive_today == 3. Fix: reserve the slot before any await, or an asyncio.Lock around check-send-insert.
2. **One channel's or task's unexpected error loses the app copy and aborts the tick.** deliver stores the app row only
   after all channel sends, and BarkChannel.send catches only httpx.HTTPError/ValueError: a BARK_SERVER typo
   (`http://pc:80a`) passes config, then every deliver raises InvalidURL - nothing queued for the iPhone (probe: 0);
   a Bark reply of JSON null/[] raises AttributeError. In Scheduler.tick, a built-in's context() raising, an inject error
   other than OpenAmikaDown, or any deliver error aborts the minute: other due tasks never run or retry, last_status is
   not updated (probe: second task (None, None)). WorkWatcher saves its known-approval set before delivering, so a failed
   deliver means that approval never rings. Fix: app row first; catch Exception per channel (status error); try/except
   per task in the tick; validate BARK_SERVER with httpx.URL at startup; isinstance(json, dict).
3. **A brain blip re-rings every pending approval as a call** (`bridge/scheduler.py` WorkWatcher._approvals):
   list_approvals swallows BrainUnavailable and returns none; the watcher replaces its known set, so on recovery every
   pending approval rings again, including ones pending at startup (probe: 1 ring, then 3 more after one down poll). Fix:
   when openamika == "down", keep the previous set.
4. **DST fall-back runs repeated times twice** (Scheduler.tick, minute_key): last_run_key holds only the last key, so
   `0,30 1 * * *` ran 4 times on 2026-11-01. Contradicts V15_DESIGN 6a and D-15. Fix: skip a minute when local.fold == 1
   and the wall time is ambiguous; test with two times in the repeated hour.

## Decided by the lead (do these too)
- Proactive alerts in quiet hours are not sent and do not count against the cap (like claim_proactive, which already
  refuses): her night-time turn stays in Chat history only. Probe today: two night reflections spend the cap and block
  heart's 07:30 greeting.
- Expiry: a call (or notify) fetched late is posted as passive, never dropped; expires_at is computed from the kind before
  any quiet-hours downgrade.
- Bark: send `"isArchive":"0"` (inside the ciphertext): Bark's history would otherwise keep every alert outside Delete All
  and the 7-day retention.
- Register the `amika://` URL scheme (CFBundleURLTypes + onOpenURL) and make deep links select the right tab
  (PhoneRootView's TabView gets a selection) - Bark's url and the notification "Open" then work.
- Reply from a notification requires authentication (.authenticationRequired: it sends an email from a locked phone).
- Approve/Deny from a notification report failure (as Reply does with notifyFailure), never fail silently.

## Non-blocking (answer each)
- Focus is never reported by the iPhone (Focus API unavailable on a free Apple ID): correct BARK.md and V15 section 5.
- Nothing produces amika-digest-item or amika-idea alerts: correct V15 5a's "Categories the Bridge sets".
- AmikaNotifications.wipe() is never called: the red team's iPhone Delete All will call it.
- The scheduler runs tasks serially (an inject can take 90 s and delay WorkWatcher; several slow tasks can push past the
  5-minute catch-up window); after a restart missed minutes aren't caught up.
- Look privacy: opening the app by hand within 120 s of a Watch Look request takes the photo; only the notification tap
  should.
- Minor: cron `*/n` in day-of-month/day-of-week uses OR (Vixie treats `*`-prefixed fields as unrestricted);
  HourlyClipRenderer.addCategory is dead code; clean_prompt keeps Cf (bidi) characters.

## Checked and fine
Bark CBC (PKCS7, 16-char IV) and GCM (no padding, 12-char IV, tag appended); per-push IV; level/call/group/url honoured
inside the ciphertext; encrypted requests carry only device_key, ciphertext and iv; the public server without a key gets
"Amika: <kind>"; keys never in logs, /alerts/channels, Settings repr or /debug; Approve is .authenticationRequired and no
other route approves; Bridge Delete All wipes alerts and claims and restores built-ins; every new route is authed (D-30);
`since` is percent-encoded.

## Unchecked
Real Bark delivery to an iPhone; Approve/Reply on Watch-mirrored notifications; CI for e4ef130 (run 46894665347
cancelled), so 82c657c's AlertsFetcher change has not been compiled.
