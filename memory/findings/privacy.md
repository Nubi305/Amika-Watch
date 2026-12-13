---
title: Privacy
type: findings
---
# Privacy

## F-privacy-1600 Delete All gaps found while checking PRIVACY.md against the code
Found 2026-12-13 by reading code, nothing run on a device. (1) The Bridge's Delete All misses backups that `backup.sh DEST` wrote outside BACKUP_DIR (default ~/AmikaBackups): data_lifecycle.py:70-91 vs backup.sh:30. (2) Delete All re-saves the hands ledger for alarms iOS refused to cancel (PhoneModel.swift:1205, PhoneHands.shared.keepRefused()). (3) The Watch mic file fallback is built but off (MicFileFallback.enabled = false, MicWatchdog.swift:141).

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L6616 subagent"],"by":["claude-code"]} -->

## F-privacy-1601 No test reads PRIVACY.md
A grep for PRIVACY across .github/scripts, amika-watch-bridge/tests and AmikaCore/Tests found nothing. PRIVACY.md's accuracy is checked only by reading the code, so re-read it after each change to storage, Delete All or the Mac's network calls.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L6688 tool"],"by":["claude-code"]} -->
