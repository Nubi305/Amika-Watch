# Re-review: claude/v15-alerts

Independent reviewer (read-only worktree, tests re-run at the commit, probes), 2026-12-02. Branch: origin/claude/v15-alerts @ 714c619 (merge-base with origin/claude/epic-brown-wgr4lg: 2d101db)

**Verdict: fix**

Tests: At 714c619: Bridge 1051 passed, 1 skipped (Bridge venv; no new dependency); AmikaCore swift test 528 passed in 79 suites. Bandit with the lead's baseline fails on B110 at scheduler.py:288. Merged with lead 685f624 (not committed): Bridge 1052 passed, 1 skipped; AmikaCore 533 passed; bandit still fails. 714c619 merged into redteam d95d773: Bridge 1078 passed, 1 skipped; bandit passes. CI run 46898653785 @714c619: the apple job compiled iOS and watchOS; the iOS UI step has the 4 failures also seen on the lead at 0de8b3e; the watchOS UI tests passed; the bridge job's pytest passed (1052) but its security scan failed (B110). The earlier review's 13 probes all pass at 714c619. 16 new probes (bark URL values, DST */20, PC asleep over fall-back, night proactive built-in, 5-way cap race, expires_at overflow, approval ring with raising channel, job blip) plus a deliver-retry probe and a trailing-dot public-Bark probe: the only failure is the trailing-dot probe, which passes once redteam is merged. The other findings print a result rather than fail an assert. The worktrees /tmp/rev2-alerts, /tmp/rev2-alerts-merge and /tmp/rev2-alerts-rt are removed. The probes are in /tmp/claude-0/-home-user/ca86516d-f3cf-5583-ae19-4a2f7e3c123e/scratchpad/rev2alerts/.

## Earlier findings

- **B1 proactive cap exceeded with Bark on (deliver check/await/insert)**: fixed. Re-ran the earlier probes test_probe_cap_race_two_concurrent_proactive and test_probe_claim_during_bark_await at 714c619: proactive_today 2, claim refused. New probe: 5 concurrent proactive delivers plus a heart claim_proactive during a 50 ms Bark await gave 2 delivered, claim False, today 2. Read AlertHub.deliver (alerts.py:363-397): no await between the cap check and the app-row INSERT.
- **B2 one channel/task error loses the app copy or aborts the tick; bad BARK_SERVER; Bark null/[] reply; watcher saves state before deliver**: fixed. Earlier probes pass: a JSON null reply raises nothing and 1 alert is queued; a [] reply in the tick leaves both tasks 'sent'; a raising built-in context() leaves the user task 'sent'; an inject ConnectionResetError still injects both; http://, http://pc:80a, 'http://my pc:8080' and https://[::1 are refused at startup. New probes: a Bark send that raises still queues the app copy with status 'error'; a hub.deliver that raises once on a new approval rings on the next poll and not after that. Read the per-channel except Exception (alerts.py:402-409) and the per-task guards in run()/tick() (scheduler.py:354-379).
- **B3 brain blip re-rings every pending approval**: fixed. Earlier probe test_probe_brain_blip_rerings_pending_approvals: 1 ring after a down poll and recovery. New probe: a job-status blip followed by recovery gives no new rings. Read _approvals: on openamika=='down' it returns and keeps the known set (scheduler.py:466-467).
- **B4 DST fall-back runs repeated times twice**: fixed. Earlier probe: '0,30 1 * * *' on 2026-11-01 runs only at 01:00 and 01:30 EDT. New probe: '*/20 1 * * *' runs 3 times, not 6. Read the local.fold skip (scheduler.py:340-344).
- **Lead: proactive alerts in quiet hours are held and use no slot**: fixed. Earlier probe test_probe_night_proactive_eats_morning_slot plus the committed asserts: both night alerts held and not delivered, the 07:30 claim succeeds, proactive_left 1, nothing queued. New probe: a proactive built-in at 02:00 gets status held_quiet_hours and uses no cap slot. It still injects first (see non_blocking).
- **Lead: late alerts posted passive and never dropped; expiry from the requested kind**: fixed. Bridge test test_a_late_night_call_keeps_the_calls_expiry passes: a night call downgraded to notify expires after 30 min. _expires_at uses requested_kind (alerts.py:442). In AmikaCore, AlertPostingPolicy.kind returns .passive past expiry and uses requestedKind for the window; its updated tests pass (528/528). Read AlertsFetcher: the first run still posts nothing.
- **Lead: Bark isArchive=0, including inside the ciphertext**: fixed. Tests assert isArchive '0' in plain, public and decrypted-ciphertext payloads. I read the Bark app source at f8d36e4: CiphertextProcessor lowercases keys and runs before ArchiveProcessor, which archives only on '1'. bark-server a365aa9 lowercases keys too.
- **Lead: register amika:// and make links select a tab**: fixed. Read Info.plist (CFBundleURLTypes with scheme amika), AmikaPhoneApp .onOpenURL -> AppNavigator, PhoneRootView TabView(selection:) with PhoneTab values, and the .open(deepLink) route -> AppNavigator. The AmikaCore DeepLinkTests pass. CI run 46898653785 compiled the iOS app (its UI tests ran).
- **Lead: Reply from a notification needs authentication**: fixed. NotificationCatalog digestItem Reply now has authenticationRequired: true. AmikaCore test replyAndApproveNeedAuthenticationButDenyDoesNot passes, and Notifications.action maps it to .authenticationRequired.
- **Lead: Approve/Deny failures are reported**: fixed. Read only: Notifications.swift:144-157 calls notifyFailure when the approval isn't found and when the result is !ok && !alreadyHandled. SparksModel.decide returns ActionResult(ok:false, error:...) on Bridge errors. App code, so no unit test; CI compiled it.
- **Non-blocking: Look photo taken when the app is opened by hand within 120 s**: fixed. Read answerPendingLook: it requires tappedId, and scenePhase .active only answers a tappedLookId set by a notification response. Both orders of didReceive and .active are handled.
- **Non-blocking: Focus doc, categories doc, Vixie */n, Cf in prompts, addCategory dead code, wipe() not called**: NOT fixed. BARK.md and V15_DESIGN were corrected; I checked the categories claim by grep (only the work watcher sets categories). The Vixie and Cf fixes are tested. Still open: HourlyClipRenderer.addCategory is dead (line 188), and AmikaNotifications.wipe() is not called on this branch (redteam 2817a24 wires it into iPhone Delete All).

## Blocking

### B1. amika-watch-bridge/bridge/scheduler.py

Bandit B110 (try/except/pass) at scheduler.py:288-289 in Scheduler.cron_text. The lead's CI security step (bandit -b bandit-baseline.json, from the redteam merge) fails on this branch's own code.

Failure scenario: CI run 46898653785 at 714c619: the bridge job fails in 'Security scans' with B110 at bridge/scheduler.py:288. I reproduced it locally at 714c619 and on 714c619 merged with lead 685f624 (exit 1). Merging alerts alone turns the lead's bridge job red. Fix: log the exception instead of pass, or add a reasoned '# nosec B110'. Alternatively, merge redteam 2817a24 in the same step: its baseline triages this entry, and I checked that bandit then exits 0 at 714c619 and on 714c619 merged with redteam.

### B2. amika-watch-bridge/bridge/alerts.py

is_public_bark (alerts.py:203-204) compares urlparse().hostname to 'api.day.app' exactly. BARK_SERVER=https://api.day.app. (trailing dot, the same public host) passes config and counts as self-hosted, so with no encryption key the full title and body go in clear to the public Bark server and APNs. That breaks the brief's must-have that the public server without a key gets only 'Amika: <kind>'. Redteam found this as RT-15.

Failure scenario: Probe at 714c619: ALERT_CHANNELS=app,bark, BARK_SERVER=https://api.day.app., no BARK_ENCRYPTION_KEY, deliver(notify 'Secret title'/'Private body'). The request goes to host 'api.day.app.' with body 'Private body'. On 714c619 merged with redteam (2817a24, whose is_public_bark judges the host httpx dials) the same probe sends 'Amika: notify'. Fix: port that change, or merge redteam together with alerts.


## Non-blocking

- Bridge-made (br-) approvals do not ring while OpenAmika is down: _approvals skips the whole poll when openamika=='down' (scheduler.py:466-467), and list_approvals still returns the Bridge's own pending ones in that state. If the brain is down at startup, the baseline is only set at the first up poll. This is latent: grep finds no feature that calls ApprovalsService.create yet.
- The fold skip makes a fall-back night run a task 0 times when the PC slept through the first pass. Probe: '30 1 * * *', PC asleep 00:40-01:10 EST, no run that night. This is the same class as the known 'missed minutes are not caught up' (5-min CATCH_UP).
- A proactive built-in with a prompt still injects at night (wakes her brain, adds a turn to Chat history) and is only held in deliver. Probe: injects ['night'], status held_quiet_hours. _make_alert checks the cap (scheduler.py:390) but not quiet hours.
- _expires_at suppresses ValueError/TypeError but not OverflowError (alerts.py:445). data['expires_at']='0001-01-01T00:00:00+01:00' makes every GET /alerts raise OverflowError (probe) until the row is purged 7 days later. Only code sets data today (heart's bedtime), so this is latent.
- _valid_bark_url (config.py:290) accepts out-of-range ports ('http://pc:99999', 'http://pc:0') and refuses an uppercase scheme ('HTTP://PC:8080'). The per-channel catch keeps the app copy, so the only effect is a Bark status of error or unreachable.
- clean_prompt now drops every Cf character, including ZWJ U+200D, so emoji ZWJ sequences in a user's prompt are split. Cosmetic.
- Stale comments: AlertOut.expires_at 'after this the iPhone does not post it' (alerts.py:138), AlertsFetcher.swift:43 'Expired: dropped', and the AlertPostingPolicy header 'An expired one is not posted' (AmikaCore Alerts.swift, 'Posting a fetched alert late' section). All three now contradict the never-dropped decision.
- HourlyClipRenderer.addCategory (line 188) is still dead code.
- Mark Done from a notification still fails silently (try? at Notifications.swift:164). The Approve/Deny decision does not cover it, but Reply and Approve report failures.
- The scheduler's last_status values (sent, sent_offline, capped, held_quiet_hours, failed, nothing_to_send, empty_reply) are not listed in V15_DESIGN section 6. Swift decodes them as free strings, so nothing breaks.
- Pre-existing: POST /scheduled-tasks/{id}/run does not check Scheduler.running, so a manual run during the tick's run of the same task runs it twice.

## Claims not checked

- BARK.md and V15_DESIGN: 'the Focus status API needs a paid Apple Developer account'. I did not verify it; the earlier review asserted it.
- Real Bark delivery to an iPhone, and isArchive=0 keeping it out of Bark's history on a device. I only read the source of Bark f8d36e4 and bark-server a365aa9.
- Reply and Approve authentication on Lock Screen and Watch-mirrored notifications, the Approve/Deny failure notifications, deep-link tab selection, and the Look tap on cold launch: compiled by CI, not exercised by any test.
- Delivered-notification screenshots are not possible on CI (the branch says so).
- The iOS UI step at 714c619 has 4 failing tests (DesignUITests dark audit, LookUITests audit, PairingUITests testSettingsPairBridgeOpensTheScanner, PhoneLabUITests audit). The lead's run at 0de8b3e has the same 4, so they are not caused by this branch. Whether they pass after merging lead 685f624 (D-46 audit change) is not known. wc-pair and install-macos were still queued when I read the run.

## Merge notes

- Merge with lead 685f624 is clean (git merge-tree: auto-merges Info.plist, PhoneModel.swift, HourlyClipRenderer.swift, bridge/config.py). The merged tree gives Bridge 1052 passed / 1 skipped and AmikaCore 533 passed, but bandit still fails with B110.
- Merge redteam (origin/claude/v15-redteam, d95d773 incl. 2817a24) in the same step. It already contains alerts e4ef130; it baselines the B110, fixes RT-15 in is_public_bark, and wires AmikaNotifications.wipe() and AlertsFetcher.wipe() into the iPhone Delete All. 714c619 + redteam merges cleanly (alerts.py, PhoneViews.swift): Bridge 1078 passed / 1 skipped, bandit exit 0, the trailing-dot probe sends only 'Amika: notify', and the earlier probes pass. That clears both blocking items.
- Conflicts with other in-flight branches (git merge-tree against 714c619). pairing: AmikaPhone/Views/PhoneViews.swift TabView lines; keep alerts' `value: PhoneTab.x` and pairing's per-tab `.demoModeBanner(model.isDemoMode)`. heart and story: bridge/features.py appends, tests/test_contract.py, AmikaCore BridgeClient.swift appends; keep both sides, with FEATURES order alerts -> scheduler -> heart/story (they read ctx.state['scheduler']). voice: tests/test_openamika_live.py.
- A new iPhone tab must add a PhoneTab case and `value:`; DeepLinkTests asserts the 5 raw values in order. LookPhase gains `.waitingForTap` (WatchViewModel). Other branches don't change those lines, but any new switch over LookPhase must handle it.
- Info.plist adds CFBundleURLTypes (scheme amika); heart and voice also edit Info.plist (auto-merge OK). No new entitlements, no new BGTask identifier (the alerts fetch rides HourlyClipRenderer.refreshIdentifier), no Time Sensitive entitlement.
- Storage: new tables alerts, proactive_claims and scheduled_tasks (CREATE IF NOT EXISTS), no ALTERs or migrations. Delete All on the Bridge restores the built-ins.
- Heart uses claim_proactive with proactive=False and quiet_exempt alerts, so the new quiet-hours hold doesn't affect it. Story's builtin-story-journal runs at 21:05, after builtin-daily-summary at 21:00.
