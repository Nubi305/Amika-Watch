# Privacy

Amika is a personal app. It has no server of its own and no company behind it. She lives on your iPhone: her mind (a
language model, downloaded once with your consent), her memory of you, her voice and her crisis screen all run there.
Your Apple Watch talks to your iPhone. A Mac is optional: if you pair one, the **Bridge** on it becomes a bigger brain
and can reach your own Gmail or Outlook if you connect them; the section "If you pair a Mac" then applies too. This page
says what is kept, where, for how long, and how to delete it. It describes the code on this branch; each row names the
files it was read from. Nothing here was measured on a real iPhone or Watch: where only a device can show it, it says
**not measured**.

## What leaves your iPhone

- **Nothing, in normal use without a Mac.** There is no analytics, no advertising, no tracking and no crash-reporting
  service; the build fails if one is added. <!-- .github/scripts/check_guards.py (banned analytics and crash SDKs) -->
- **Her mind's download, with your consent:** model files from Hugging Face (`huggingface.co`, the only host the
  download list allows), plain downloads of public files at pinned versions, on Wi-Fi unless you allow cellular.
  Nothing of yours is sent with them. <!-- PhoneModels/phone_models.json (allowed_hosts); AmikaCore/Sources/AmikaCore/ModelFetch.swift -->
- **What you choose to share:** a crash report (Share Diagnostics) or a memory file (Export her memory…) goes only
  where you send it. A helpline link opens only when you tap it. <!-- AmikaPhone/Services/DeviceDiagnostics.swift; AmikaPhone/Views/KeepMemoryViews.swift -->
- **With a Mac paired:** your turns, settings, weather location and calendar context go to the Bridge on that Mac
  (below). Without a pairing none of these calls is made. <!-- AmikaPhone/Models/PhoneModel.swift (client(), pushSettings); AmikaPhone/Services/DayContextRelay.swift -->
- **Apple:** speech to text runs on the iPhone (SpeechAnalyzer, or on-device-only SFSpeechRecognizer), and the Watch
  link is Apple's WatchConnectivity; what Siri does with an "Ask Amika" phrase is Apple's, not read for this.
  <!-- AmikaPhone/Services/AnalyzerSpeech.swift; AmikaPhone/Services/LiteAmika.swift; AmikaPhone/Intents/ -->

## What is collected, and what is not

- **Collected:** what you say (as audio for one turn, then as text), her replies, the facts she learns about you, your
  settings and helpline country, photos when you ask her to look, and, with a Mac, the mail you connect (sender,
  subject, a short snippet, never the body or attachments) and, only if you turn Health Context on, your latest heart
  rate, steps and workout.
- **Not kept:** your voice audio and photos. They stay in memory for the moment they are used and are not written to
  disk by Amika's code. Photos never go to your Photos library. One exception, off until you turn it on on the Watch
  (Errand > Turn On Errands): an errand you record on the Watch is written to the Watch's cache so it can wait for your
  iPhone, sent to the iPhone, held there in its cache only until it is read into memory (moments), and deleted on both
  as soon as the iPhone has answered, after a day if the iPhone never got it, or by Delete All. It is never backed up.
  The iPhone keeps each errand's result (where it stands, and Amika's one line, which may repeat what you asked; never
  your audio) for a day, so a recording the Watch sends again gets the same answer and is deleted there; Delete All
  removes them. Errand > Turn Off Errands, and Delete All, turn errands off and delete any recording still waiting on
  the Watch. <!-- AmikaWatch/Interaction/WristErrandWatch.swift; AmikaPhone/Services/PhoneWristErrands.swift -->
- **Location:** read only when you ask her about the weather or places near you, or with a Mac paired and Weather on (off by default),
  and only once iOS allows it: one reduced-accuracy fix, rounded to about 1 km. When you ask, the iPhone sends that
  rounded location, and nothing else of yours, straight to Open-Meteo and keeps neither it nor the forecast. With
  Weather on, it goes to the Bridge, which asks Open-Meteo and keeps it in memory only. Otherwise the apps do not read
  it; your time zone is used with each turn. <!-- AmikaPhone/Services/PhoneWeather.swift; AmikaCore/Sources/AmikaCore/HandsWeather.swift; AmikaPhone/Services/DayContextRelay.swift; amika-watch-bridge/bridge/weather.py -->
- **Music:** when you ask her to play something, she reads your music library on the iPhone (genres and artists) to
  pick songs for the Music app's player, and only once iOS allows it. Nothing about your music leaves the iPhone. <!-- AmikaPhone/Services/PhoneMusic.swift; AmikaCore/Sources/AmikaCore/HandsMusic.swift -->
- **Messages and calls:** when you ask her to text or call someone, she opens the Messages sheet or iOS's call
  prompt, prefilled; you send or confirm, she never does. A name is looked up in your contacts on the iPhone, only
  once iOS allows it, for that ask alone, and only under "Find people in your contacts" in what she may do (ask first
  until you change it); no number is kept or logged. When more than one contact has that name, she asks which and her
  line names them: that line stays in the Chat screen's cache on the iPhone (`chat-cache.json`: the newest 50 lines,
  at most 7 days), like any of her lines, until it ages out or Delete All. With your Mac, a message she sends from it
  looks the name up in the Mac's Contacts under the same switch (off: never; ask first: only for a call she asks you
  about before it runs, whose question names who she found). <!-- AmikaPhone/Services/PhoneCompose.swift; AmikaCore/Sources/AmikaCore/HandsCompose.swift; amika-watch-bridge/bridge/hands/imessage.py -->
- **Shortcuts:** when you ask her to run one of your shortcuts by name, and you say yes (ask first until you change
  it), she opens it in the Shortcuts app. iOS tells her nothing of what it did, and she reads no list of your
  shortcuts. <!-- AmikaPhone/Services/PhoneShortcuts.swift; AmikaCore/Sources/AmikaCore/HandsShortcuts.swift -->
- **Share to Amika:** a photo, link or text you share to her from another app's share sheet waits in the app's
  own App Group folder on your iPhone until you open Amika, which reads it once and deletes it. A photo goes to your
  paired Mac as a Look does (no Mac, or Look off: deleted unseen). A link or text stays only in the app's memory for
  30 minutes, as data she may talk about; it is never filed in her memory (what you say about it is, as your own words), the
  Mac is told only that you shared something, and she never opens a link. Her reply about it stays in her turn
  history on the iPhone (her conversation, kept as any of her replies), which Delete All clears. Off in What Amika may do (`share.receive`): deleted unread. Delete All deletes what waits.
  <!-- AmikaShare/ShareViewController.swift; AmikaPhone/Services/PhoneShare.swift; AmikaCore/Sources/AmikaCore/ShareInbox.swift -->
- **Place reminders:** when you ask her to remind you as you arrive at or leave a place ("when I get home", "next
  time I'm at the store"), the iPhone watches a circle of at least 150 m around that place, and only that place,
  until the reminder rings once. It keeps no location history: only the places you asked about (and home and work,
  once you set them), with your words for what to remind you of, in a private file on the iPhone that is left out of
  backups. A named place is looked up with Apple Maps (the words and the area, as a Maps search); nothing else
  leaves the iPhone. iOS's "Always" location is asked for only when you set a place reminder, once: when you first
  set one, or, if you gave "While Using", once more as iOS's own upgrade. If Precise Location is off for Amika, iOS
  is asked to turn it on for now, for this, and she tells you where to keep it on in Settings; the rest of Amika
  still uses your location rounded to about 1 km. Turning it off in What Amika may do (`places.remind`, ask first
  until you change it) stops every watch at once and drops the place reminders (home and work stay until you clear
  them or Delete All); while it is off nothing is watched, no location is asked of iOS, and the app does not open
  iOS's place monitor at launch. Delete All stops every watch the iPhone keeps for Amika and deletes the file.
  <!-- AmikaCore/Sources/AmikaCore/PlaceReminders.swift; AmikaCore/Sources/AmikaCore/HandsPlaceRemind.swift -->
- **Sleep, steps and heart rate:** when you ask her how you slept, your steps or your heart rate, and you say yes (ask
  first until you change it), she reads only those from Apple Health on the iPhone, never writes to it, and says the
  numbers once. They never leave the iPhone and are not kept in her history or her memory; the line she said stays in
  the Chat screen's cache on the iPhone (`chat-cache.json`: the newest 50 lines, at most 7 days), like any of her lines. <!-- AmikaPhone/Services/PhoneHealth.swift; AmikaCore/Sources/AmikaCore/HandsHealth.swift -->
- **Apple Home:** only in a build made with HomeKit, and only once you turn on Read my home or Change my home in
  Settings > Her soul > Her home (Read is "ask first" and Change is off until you change them; with both off she never
  asks iOS for your home). She reads your lights, plugs, thermostat, locks and doors on the iPhone when you ask, and
  changes only what you put on her list there. Locks, doors, garage doors and alarms need your yes each time, on the
  unlocked iPhone. Your home never leaves the iPhone; only the list (ids and names, `home.json`, out of backups) is
  kept, and Delete All forgets it. Her line stays in Chat's cache like any of her lines. Apple Home itself is not changed by Delete All. <!-- AmikaPhone/Services/PhoneHome.swift; AmikaCore/Sources/AmikaCore/HomeHands.swift -->
- **Where you parked:** when you say "remember where I parked", the iPhone takes your location once, precisely
  (within about 100 m or it is not kept), and keeps it with your own words ("level three row g") in a private file
  on the iPhone, left out of backups, for 14 days or until you park again, say "forget where I parked", or Delete
  All. With only approximate location allowed for Amika she keeps your words and no spot. It goes nowhere until
  you tap Open in Maps under "take me to my car": that hands the spot to Apple Maps on your iPhone or Watch, as any
  route you open there.
- **Where am I:** when you ask, the iPhone takes your location once and asks Apple Maps what street and town that
  is (the location goes to Apple for the lookup, as a Maps search does). She says it and keeps neither the location
  nor the answer: her memory holds only that she told you where you were. Her spoken line stays in Chat like any
  of her lines, until you delete it. <!-- AmikaPhone/Services/PhoneReach.swift (whereAmI) -->
- **Open in Maps:** the button under a places answer holds the place's name and spot in memory only, and nothing
  goes to Maps until you tap it. Asked from the Watch, the place is sent to your Watch for its own button.
  <!-- AmikaPhone/Views/ReachButtonRow.swift; AmikaWatch/Services/ReachWatch.swift -->
  <!-- AmikaPhone/Services/PhoneReach.swift; AmikaCore/Sources/AmikaCore/ReachDesk.swift (ParkedSpot) -->
- **Calls:** iOS tells Amika, while she runs, only that a call began, connected or ended: never who, never a number,
  never what was said. She uses it to offer, once and within her daily limit of unprompted lines, to take a note or a
  reminder after a call you were on, or to help you text back after one that went unanswered. Nothing about a call
  is kept after that offer. Asked from the Watch, "call Rowan" looks the name up on the iPhone and hands the Watch
  that one number to open its own call prompt; the Watch keeps nothing.
  <!-- AmikaPhone/Services/PhoneReach.swift (PhoneCallsAfter); AmikaCore/Sources/AmikaCore/ReachLink.swift -->
- **Not collected:** contacts (read only when you ask her to text or call someone, as above), and anything for analytics. Your calendar is read on the iPhone when you ask her about
  it, or, with a Mac and Calendar on, its next 1 to 3 events go to the Bridge; Amika never changes it.
  <!-- AmikaPhone/Services/DayContextRelay.swift; amika-watch-bridge/bridge/day_context.py -->

## On your iPhone and Watch

| Data | Where it lives | How long | How to delete |
|---|---|---|---|
| Her memory of you: what you said and her replies (each cut at 4,000 characters), the facts she learned (including the ones she inferred from a conversation, kind "learned") and their history | iPhone: `Application Support/Memory/memory.sqlite3`, excluded from backups (not measured on a device), readable after the first unlock | The newest 5,000 turns and up to 2,000 facts, oldest first out | Delete All. Or bring in a memory file, which replaces it. | <!-- AmikaPhone/Services/PhoneHerMind.swift; AmikaCore/Sources/AmikaCore/MemoryStore.swift (keepTurns, maxFacts, addTurn); AmikaCore/Sources/AmikaCore/HerMemoryFiles.swift -->
| How her memory keeps time (docs/MEMORY_TIME.md). For each fact: when it became true, the turn it came from (a link to that turn, not a copy of its words), how many times you said it, how many times she used it and when last, how sure she is (suspected, confirmed, established) and when she last checked it with you. For each closed fact (its history): from when to when it was true, its turn and why it closed. For each promise of hers: the turn's id, its number in her reply, raised or done, and a time, never her words. A closed fact can enter her prompt ("No longer true (until …)") when you ask how things were before, and only while she still holds the fact it was. A nightly pass on the iPhone, only while it is charging and with no network, merges facts you said twice, closes month-old follow-ups and settles what she drew about a home or work you changed; it writes only in this file. | iPhone: in her memory's file above | As long as the fact or the turn; a promise's mark until the nightly pass after its turn is gone | Forget of a fact removes its counts and its history. A promise's mark goes at the next nightly pass after its turn is gone. Delete All removes all of it. | <!-- AmikaCore/Sources/AmikaCore/MemoryStore.swift (why, promises, nightly, wasLines); AmikaCore/Sources/AmikaCore/MemoryNight.swift; AmikaPhone/Services/MemoryNightTask.swift; docs/MEMORY_TIME.md -->
| Exchanges waiting for her to learn from them | iPhone: `learn-queue.json` beside her memory | At most 32, until learned | Delete All | <!-- AmikaCore/Sources/AmikaCore/LearnQueueFile.swift -->
| Chat on the iPhone screen | iPhone: `Application Support/Private/chat-cache.json`, excluded from backups, readable after the first unlock | The newest 50 lines, at most 7 days | Delete All | <!-- AmikaCore/Sources/AmikaCore/PhoneWiring.swift (ChatCache); AmikaCore/Sources/AmikaCore/PrivateFiles.swift -->
| Turns answered on the iPhone, waiting for a paired Mac | iPhone: `Application Support/Private/phone-brain-outbox.json` | At most 50, at most 7 days; sent when the Mac answers | Delete All | <!-- AmikaCore/Sources/AmikaCore/BrainChoice.swift; AmikaPhone/Services/PhoneBrain.swift -->
| Her last reply until the Watch confirms it (her text, and the helpline card if one showed; never her voice) | iPhone: `Application Support/Private/reply-kept.json` | Until the Watch confirms it | Delete All | <!-- AmikaCore/Sources/AmikaCore/ReplyParts.swift; AmikaPhone/Services/PhoneServices.swift -->
| Her mind's working state (a cache of the conversation so far) | iPhone: `Application Support/Mind` | Until replaced | Delete All | <!-- AmikaPhone/Services/PhoneMindFiles.swift -->
| Your voice when you talk | Memory on the Watch and the iPhone for one turn; speech to text on the iPhone | One turn | Nothing is kept. Today no audio file is written on the Watch (a one-turn file fallback is built and switched off); if a real Watch needs it, this may change. | <!-- AmikaWatch/Services/AudioManager.swift; AmikaCore/Sources/AmikaCore/MicWatchdog.swift (MicFileFallback.enabled = false) -->
| "Hey Amika" snippets (Always Listening, off by default) | Memory: Watch to iPhone, checked by on-device speech recognition | The check only | Nothing is kept; only counters, the speech gate's counts and timings, and your consent flag (Delete All clears them). | <!-- AmikaPhone/Services/WakeVerifier.swift; docs/ALWAYS_LISTENING.md -->
| iPhone mic while her lite voice plays (barge-in, on by default when her voice is downloaded) | Memory on the iPhone: 256 ms chunks into Silero VAD on device | Seconds: only while her reply plays, plus 1 s | Nothing is kept: no audio, no text, no counts. Off: Settings > Lite Amika > "Stop her when I talk". | <!-- AmikaPhone/Services/LiteVoice.swift (BargeInListener); docs/LITE.md -->
| Meaning vectors (none are made yet: the app holds the code, nothing calls it, so no fact has one; this row says how they will be kept). To find memories that say the same thing in other words, the iPhone turns each of her facts about you into 384 numbers, with a model already inside the app (the crisis screen's, without its crisis part). They are not your words, but they are made from them. | iPhone: in that fact's own row in her memory's file, in app files excluded from backup (and, with the row, in the copy kept so a crisis-flagged turn can take back what it wrote). Chat lines and fact history get none stored: theirs are kept in memory only and made again after a launch. Never sent anywhere. "Keep her memory" files never hold them: the export blanks them in its copy (her memory on this iPhone keeps its own), and bringing a file back drops any it carries; the iPhone that brings it back would make its own from the facts' text. | As long as the fact | Forget or Fix of the fact removes its numbers. Delete All removes all of them. | <!-- AmikaCore/Sources/AmikaCore/MeaningEncoder.swift; AmikaCore/Sources/AmikaCore/MeaningRank.swift; AmikaPhone/Services/PhoneMeaning.swift; AmikaCore/Sources/AmikaCore/MemoryStore.swift (exportMemory, importMemory, saveVectors); docs/MEANING.md -->
| Crash and hang reports (Apple's MetricKit) | iPhone: `Application Support/Diagnostics`, excluded from backups | Until you delete them | Settings > Debug Info > Delete Diagnostics, or Delete All. They leave only when you tap Share Diagnostics. | <!-- AmikaPhone/Services/DeviceDiagnostics.swift; AmikaCore/Sources/AmikaCore/DeviceDiagnostics.swift -->
| What the app was doing before a crash or hang (crash-shield): the last 200 events as names and numbers, whether the last run ended badly, Safe Mode, which parts stepped down after a crash, and the crash and hang reports made from them; how often and how long the iPhone's main thread stopped, with the names of the code it was running; what KSCrash (a local-only crash recorder, MIT) records about a crash or a memory kill. Its raw report, kept only until the next launch, holds the crash's details: every thread's stack and registers, a dump of the crashed thread's stack memory (which can hold bytes of what the app was handling) and an exception's message. At the next launch only its kind, the signal and exception names and the crashed thread's code names are copied into the shield's report, and the raw report is deleted | iPhone and Watch: `Application Support/CrashShield` (KSCrash's: its `Native` folder), excluded from backups | The events: replaced each launch; reports: the newest 20; KSCrash's raw reports: deleted at the next launch; its record of the current run (run id, OS and app versions, a hash of the vendor id, time zone, boot time, memory levels): replaced each launch | Delete All (the parts' step-down levels and KSCrash's record of the current run stay: they are about the version and this run, and KSCrash needs them to tell how the run ended). A report leaves the device only when you tap Send report and choose where; a Watch report goes to your iPhone only when you tap Send to iPhone. None of your messages, names or places are in them. | <!-- Shared/AppCrashShield.swift; Shared/NativeCrashCatcher.swift; AmikaCore/Sources/AmikaCore/CrashShield*.swift, NativeCrash.swift, FreezeLog.swift; AmikaPhone/Services/PhoneFreezeProbe.swift -->
| Settings, your helpline country, the lite persona | iPhone and Watch app storage (UserDefaults) | Until you change them | Delete All resets them; Settings > Lite Amika > Delete Lite Data clears the persona | <!-- AmikaCore/Sources/AmikaCore/Settings.swift (crisisCountry); AmikaPhone/Models/PhoneModel.swift (wipeThisPhone, wipeLite) -->
| The Mac's address and Face ID lock switch, the Watch's record of the last Delete All it carried out (id and time), the "Keep downloaded model files" choice, when diagnostics were last deleted, the wipe's own unfinished mark; the Bridge API key | iPhone app storage; the key in the Keychain | Until you change them | Kept by Delete All, so a paired Mac stays paired. Remove the app to remove them. | <!-- AmikaCore/Sources/AmikaCore/DeleteAll.swift (keptKeys, keychain) -->
| Model files: her voice (Kokoro: downloaded with her mind, or on its own from Settings), Silero VAD, her mind (downloaded once, with your consent) and the crisis screen. They hold no data about you. | Bridge: `MODEL_DIR`. iPhone: inside the app (bundled: the VAD and the crisis screen), or app storage (LiteModels, PhoneModels), excluded from backup, never sent anywhere. | Until deleted | Delete All and Delete Lite Data keep the iPhone's downloaded files by default, so they are not downloaded again; Settings > Her mind on this iPhone > "Keep downloaded model files" decides. Your consent to her mind's download always goes with Delete All, so it asks again. Delete `MODEL_DIR` by hand on the PC. | <!-- bridge/model_files.py; AmikaPhone/Services/LiteVoice.swift; AmikaPhone/Services/ModelDownloads.swift; AmikaCore/Sources/AmikaCore/ModelFetch.swift (ModelKeep) -->
| Amika's art (her look, made on your PC; not data about you) | PC: `ART_PACK_DIR` (never in git). iPhone and Watch: app storage (ArtPack), excluded from backup. Served only on your LAN or tailnet. | Until deleted, or two checks in a row find no art on the PC | Delete All or Settings > Amika > Remove Downloaded Art clears the iPhone and Watch copies. The PC keeps it, so the devices fetch it again at the next connection; to remove it for good, delete the folder on the PC. | <!-- bridge/art_pack.py; AmikaPhone/Services/ArtPackSync.swift; AmikaWatch/Services/ArtPackReceiver.swift; docs/ALIVE.md -->
| Her 3D model, if you import one (a VRM you made in VRoid Studio; her look, not data about you) | iPhone only: app storage (Her3DModel), excluded from backup and unreadable while the iPhone is locked. Checked and its hair and clothes springs tuned on the iPhone. Never sent to the Watch, a Mac or anywhere else; never in this project's code, tests or builds. | Until you remove it | Settings > Appearance > Remove Her 3D Model, or Delete All. Your own file in Files is not touched. | <!-- AmikaPhone/Live3D/Live3DImport.swift; AmikaCore/Sources/AmikaCore/Live3D/VRMModelCheck.swift; tools/live3d/springcheck/Sources/Live3DTune/SpringTuner.swift -->
| Reminders, timers and alarms she sets on the iPhone (Mac away, or the iPhone as her mind) | iPhone: its own notifications and AlarmKit alarms, and a list of up to 64 of them (time, kind, the words of the reminder) in an app file excluded from backup so she can list and cancel them. An alarm's notification shows "Alarm", not your words | Until it rings, you cancel it, or Delete All | Delete All removes the list, her alarms and timers, and her pending notifications | <!-- AmikaPhone/Services/PhoneHands.swift; AmikaCore/Sources/AmikaCore/Hands.swift (HandsLedger) -->
| Spotlight's copy of the reminders she set on the iPhone | iPhone: Spotlight's index on the device (what to be reminded of, and when), so a search finds them | Until it rings or you cancel it; emptied and made again from her list at each launch | Delete All empties it | <!-- AmikaPhone/Intents/SiriToolIntents.swift (ReminderIndex) -->
| Things that wait on you ("Needs you"): a reminder that rang, something Amika couldn't set, a question about your life she didn't know the answer to (your question, cut to 200 characters), and with a Mac paired, an approval | iPhone: one file, `needs-you.json`, in its private app files, excluded from backup. Your question's words never go into a notification while "Keep her words off the locked screen" is on (it says "Something Amika didn't know"); the Watch gets one-line titles, and an approval's detail cut at 160 characters. Nothing she couldn't set or didn't know is written for a crisis-flagged turn or a turn in the hour after one. | At most 7 days (something she couldn't set: 3 days; an approval: until it expires, then 24 hours) | Delete All removes the file; answering or dismissing an item removes it | <!-- AmikaCore/Sources/AmikaCore/NeedsYou.swift; docs/NEEDS_YOU.md -->
| Your calendar when you ask her about it (Mac away, or the iPhone as her mind) | Read on the iPhone with EventKit; she adds a one-off event only when you ask and say yes to her read-back, and never moves or deletes one; the permission is asked the first time you ask | The turn only: her answer, like any reply, may be kept with her lite turns | Nothing of the calendar is kept; turn off access in iOS Settings > Privacy > Calendars | <!-- AmikaPhone/Services/PhoneHands.swift; AmikaPhone/Services/PhoneCalendarWrite.swift; AmikaCore/Sources/AmikaCore/HandsCalendar.swift; AmikaCore/Sources/AmikaCore/HandsCalendarAsk.swift; AmikaCore/Sources/AmikaCore/HandsCalendarAdd.swift -->
| Your lists ("add milk to my shopping list") | Kept in her memory on the iPhone, apart from her memories of you: never in her prompt or what she recalls; clearing a list is asked first | Until you take an item off, clear the list, or Delete All | Swipe an item away in the memory view, say "clear my shopping list", or Delete All | <!-- AmikaCore/Sources/AmikaCore/HandsLists.swift; AmikaPhone/Services/PhoneLists.swift -->
| Hourly line (time, count, first names, subjects; at most 300 characters) and its sound | iPhone and Watch app storage; notifications booked for the next 12 hours | Until 15 minutes past its hour. A delivered notification stays in Notification Center until you clear it. | Deleted by itself; never in device backups (D-39); clear old notifications yourself | <!-- AmikaPhone/Services/HourlyClipRenderer.swift; AmikaWatch/Services/HourlyVoiceClips.swift; docs/HOURLY.md -->
| An answer you send to the iPhone (Send to Phone) | iPhone Chat (memory), the clipboard and a notification | Until replaced or cleared | Clear the notification; copy something else | <!-- AmikaPhone/Interaction/IdeaRelay.swift; AmikaPhone/Models/PhoneModel.swift -->
| The latest digest, her last line, approvals and Quick Ideas waiting to send, on the Watch | Watch app storage: at most 10 threads (sender, subject, a snippet of at most 120 characters) | Until the next one replaces it | Delete All on the iPhone wipes the Watch too | <!-- AmikaWatch/ViewModels/WatchViewModel.swift (wipeThisWatch); AmikaCore/Sources/AmikaCore/WCMessage.swift -->
| Complication and widgets: needs-reply count, up to two first names, the day's events | Shared app storage and WidgetKit's timeline on the device | Until the next digest | Delete All (PetStore and DayStore are cleared) | <!-- Shared/PetStore.swift; AmikaCore/Sources/AmikaCore/ComplicationTimeline.swift; AmikaWatch/ViewModels/WatchViewModel.swift -->

If you back up your iPhone, app data not marked as excluded and the Keychain item can be in that backup
(docs/SECURITY.md, RT-12 and RT-13). App data on an unlocked phone or Watch can be read by whoever holds it.

## Keep her memory (export and bring back)

Settings > Privacy & Data > **Export her memory…** writes her memory (turns, facts and their history) to one
`.amikamemory` file, locked with a passphrase you choose (at least 8 characters): AES-256-GCM with a key from
PBKDF2-HMAC-SHA256 (600,000 rounds). You pick where it goes; nothing sends it anywhere, and there is no way to open it
without the passphrase. **Bring her memory from a file…** (or the row in setup while her memory is empty) replaces what
she knows with the file's, never merges, and asks first if she knows anything. Delete All does not delete a file you
exported: it is yours, in Files. <!-- AmikaCore/Sources/AmikaCore/MemoryExport.swift; AmikaCore/Sources/AmikaSeal/CryptoMemorySealer.swift; AmikaCore/Sources/AmikaCore/KeepMemoryWords.swift; AmikaPhone/Views/KeepMemoryViews.swift -->

## Delete All

Settings > Privacy & Data > **Delete All My Amika Data** (type DELETE) wipes this iPhone: her memory and the learn
queue, Chat, the turns waiting for a Mac, her last reply, her mind's working state, diagnostics, reminders and alarms
she set, notifications, art, her imported 3D model, settings and your helpline country, the list of what she may change in your Apple Home, and your consent to her mind's download (so it asks
again). Her downloaded model files stay only if "Keep downloaded model files" is on. It tells the Watch, which wipes
its digest, last line, waiting messages, complication data, hourly clips and settings. If the app is closed in the
middle, the wipe finishes at the next launch. If iOS refuses to cancel an alarm, Amika keeps that alarm's entry and
says which. With a Mac paired, it then asks the Bridge to delete everything there too (below); without one: "No Mac is
paired, so there is nothing else to delete". <!-- AmikaCore/Sources/AmikaCore/DeleteAll.swift; AmikaPhone/Models/PhoneModel.swift (wipeThisPhone); AmikaWatch/ViewModels/WatchViewModel.swift (wipeThisWatch); AmikaPhone/Views/PhoneViews.swift -->

It does not reach: a memory file you exported, a backup of your iPhone, Apple Health, or the Mac's address, Face ID
switch and API key (kept so the pairing still works).

## If you pair a Mac

Then the Bridge on that Mac keeps the following. Without a Mac, none of it exists.

| Data | Where it lives | How long | How to delete |
|---|---|---|---|
| Your voice when you talk | Memory on the Watch, iPhone and Bridge; then OpenAmika's speech to text on your PC | One turn. The Bridge zeroes its copy after speech to text. | Nothing is kept. | <!-- bridge/app.py (/audio); AmikaWatch/Services/AudioManager.swift -->
| What you say and her replies | Bridge: `bridge.db` (text, session id, time). iPhone: Chat's last 50 lines, and the turns answered on the iPhone waiting for her brain on the Mac (at most 50), in app files excluded from backup, readable after the first unlock. | Bridge: the newest 500 lines. iPhone: 7 days | Delete All | <!-- bridge/chat_history.py; AmikaPhone/Models/PhoneWiring.swift; AmikaPhone/Services/PhoneBrain.swift; AmikaPhone/Services/PhonePrivateFiles.swift -->
| Her memory of you | OpenAmika's own files on your PC | Until deleted | Delete All in live mode asks OpenAmika to wipe it. OpenAmika first copies it to `memory_f/backups/<id>`: delete that folder by hand. | <!-- bridge/openamika_wipe.py; bridge/data_lifecycle.py -->
| Lite Amika turns (PC asleep) | iPhone (at most 50 turns), then the Bridge's chat history | Until sent to the Bridge | iPhone: Settings > Lite Amika > Delete Lite Data. Bridge: Delete All. | <!-- AmikaPhone/Models/PhoneModel.swift; bridge/lite_history.py -->
| Mail: sender, subject, snippet, how it was sorted | Bridge memory only; the iPhone's memory | Dropped once older than 24 hours | Delete All, or it ages out | <!-- bridge/messages.py; bridge/mail_sources.py -->
| Mute, snooze and done marks; muted sender addresses | `bridge.db` | Marks: 48 hours. Muted senders: until you unmute. | Delete All | <!-- bridge/messages.py -->
| Gmail and Outlook sign-in tokens | `bridge.db`, encrypted with `BRIDGE_TOKEN_KEY` from `.env`. Never on the iPhone or Watch. | Until you disconnect | `python -m bridge.connect disconnect gmail` (Google's token is also revoked) or `outlook`; Delete All | <!-- bridge/tokens.py; bridge/connect.py -->
| Photos for Look | Memory on the iPhone and the Bridge; the vision model you chose on your PC | Seconds. Wiped after the description. GPS and other metadata are removed first. | Nothing is kept. | <!-- bridge/vision.py; AmikaPhone/Services/PhoneServices.swift -->
| What she saw (the description) | iPhone memory; sent with your next turns as her context | Until the app closes or the next Look | Nothing is kept on the Bridge. | <!-- AmikaPhone/Models/PhoneModel.swift (lastLook); bridge/openamika.py -->
| Health: heart rate, steps, workout (Health Context, off by default; only the Watch's readings are sent, never the iPhone's) | Bridge memory, latest value only; added to her context | Used for 15 minutes; then dropped at the next purge, or at once when you turn Health Context off | Turn Health Context off, or Delete All. Your Health app data stays in Apple Health. | <!-- bridge/health_context.py; bridge/user_settings.py -->
| Quick Ideas | `bridge.db`; unsent ones wait on the Watch or iPhone | 30 days on the Bridge | Delete All | <!-- bridge/ideas.py; AmikaWatch/Interaction/QuickIdea.swift -->
| Feedback; approvals (a reply waiting for your Yes); Amika Lab results (timings and counts) | `bridge.db` | 30 days; 24 hours; 90 days | Delete All | <!-- bridge/feedback.py; bridge/approvals.py; bridge/diagnostics.py -->
| Persona summary (short excerpts of her persona and the name OpenAmika uses for you) | `bridge.db`; iPhone app storage | Until a newer copy replaces it | Delete All; Delete Lite Data | <!-- bridge/persona_cache.py; AmikaPhone/Models/PhoneModel.swift -->
| Bridge API key | PC: `.env`. iPhone: Keychain. Never on the Watch. | Until you change it | Put a new `BRIDGE_API_KEY` in `.env`; the old key stops working within seconds. | <!-- bridge/keys.py; AmikaPhone/Services/PhoneServices.swift -->
| Settings (quiet hours, inbox switches, health opt-in, wake phrase, crisis card switch) | The iPhone sends a copy to `bridge.db` when you change them | Until you change them | Delete All resets the Bridge's copy | <!-- AmikaPhone/Models/PhoneModel.swift (syncBridgeSettings); amika-watch-bridge/bridge/user_settings.py -->
| What she found on the web (web-eyes: the tool, her line, the links) | `bridge.db` | 7 days | Delete All | <!-- amika-watch-bridge/bridge/eyes/routes.py -->
| Your sign-ins to the sites you let her read (X, Reddit, YouTube, news) | Her browser's profile on the Mac only: `~/Library/Application Support/Amika/browser` (cookies the sites set when you signed in there). Never in git, logs, CI or backups; your passwords go to the sites, never to Amika. | Until you sign out | `python -m bridge.eyes logout` or `./setup-mac.sh --browser off`. Delete All leaves it (it is your sign-in, not her notes). | <!-- amika-watch-bridge/bridge/eyes/browser.py -->
| What you have been looking for (history.recent, ask first) | Read from Safari's and Chrome's own history on the Mac into a private temporary copy, deleted at once | One turn: never saved, sent or logged by her | Nothing is kept. Delete All never touches your browsers' own history. | <!-- amika-watch-bridge/bridge/eyes/history.py -->
| Backups | `~/AmikaBackups` (or `BACKUP_DIR`): copies of `.env` and `bridge.db` | The newest 8 are kept | Delete All deletes them. A backup you wrote elsewhere with `backup.sh <folder>` is not reached: delete it by hand. | <!-- amika-watch-bridge/backup.sh; amika-watch-bridge/bridge/data_lifecycle.py (delete_backups) -->

Time limits are applied by the daily purge (at 03:00 and when the Bridge starts), so a row can outlive its limit by up
to a day.

The Bridge's Delete All runs from the iPhone's button, or on the Mac (use your port and key; the word `DELETE` is the
confirmation):

```bash
curl -X DELETE http://127.0.0.1:8000/data -H "X-API-Key: <your key>" -H "Content-Type: application/json" -d '{"confirm":"DELETE"}'
```

It wipes every Bridge store (the tables and what is held in memory) and its backups, compacts `bridge.db` and empties
its write-ahead log. In live mode it then asks OpenAmika to wipe her memory. The answer gives counts only. If a backup
had `bridge.db` open at that moment, some deleted text can stay in `bridge.db-wal` until the next purge: run it again.
It does not reach OpenAmika's own backup of her memory, `bridge.log` (no message text, but ids and times), or your
Gmail and Outlook mailboxes. <!-- amika-watch-bridge/bridge/data_lifecycle.py; amika-watch-bridge/bridge/storage.py -->

With the API key you can also read your data from the Bridge: `GET /chat/history?limit=500`, `GET /ideas`,
`GET /settings`, and on the Mac `python -m bridge.feedback`.

## What is logged

The Bridge writes JSON lines to `bridge.log` (Windows: `%APPDATA%\AmikaBridge\logs`; Mac: `~/Library/Logs/AmikaBridge`;
otherwise `amika-watch-bridge/logs`). It rotates at 10 MB and keeps 3 files. Only listed fields are written: times,
request paths and status codes, durations, a salted hash of the IP address (new salt each run), thread, digest and
session ids, counts, timings, store and setting names, approval ids and decisions. <!-- bridge/logging_setup.py -->

**Never logged:** what you say, her replies, transcripts, mail text, senders, subjects, photos, audio, health values,
keys or tokens. A filter also removes any key or token that slips into a message, and the tests scan every log file
for every key and every text of 8 or more characters they sent. The apps write no log file; the iPhone prints one
line, without content, when a message to the Watch fails. <!-- bridge/logging_setup.py; amika-watch-bridge/tests/conftest.py -->

## Who else sees anything

- **Hugging Face**, for plain downloads of public files at pinned versions; nothing of yours is sent:
  (1) her mind's download on the iPhone, with your consent (above); (2) the Bridge's Lite Amika voice files, when you tap
  "Download the Kokoro voice from your PC" or run `python -m bridge.model_files fetch`; (3) model weights, only if you
  run the art tools (your reference image stays on your machine). <!-- PhoneModels/phone_models.json; bridge/model_files.py; art/generate.py; art/README.md -->
- **Google and Microsoft**, only if you connect Gmail or Outlook. The Bridge reads recent mail metadata and sends a
  reply only after you confirm it. You sign in on your PC with your own OAuth app. <!-- bridge/mail_sources.py; bridge/connect.py -->
- **OpenAmika** runs on your PC, but which model its brain uses is set in OpenAmika, not here. If you give it a cloud
  model (OpenRouter, for example), what you say goes there with her context: the time and time zone, your device, a
  short digest summary, the last Look description and, if Health Context is on, your health values. Use Ollama models
  in OpenAmika to keep it on your PC. <!-- bridge/openamika.py (build_context_line); docs/OPENAMIKA_API.md; docs/DECISIONS.md D-12 -->
- **Ollama** runs on your PC or home network. Mail sorting and the Look route both refuse an Ollama cloud model or a
  remote Ollama: the Bridge will not start with one. <!-- bridge/triage_llm.py local_model_problem; bridge/config.py -->
- **Apple:** Lite Amika and the "Hey Amika" check run on the iPhone, on device. <!-- AmikaPhone/Services/LiteAmika.swift; AmikaPhone/Services/WakeVerifier.swift -->
- **Tailscale**, only if you set it up for use away from home (D-34). The Bridge then puts your Tailscale address in
  the pairing code. <!-- bridge/config.py; bridge/pairing.py -->
- **Your home network:** on home Wi-Fi the iPhone may use plain HTTP, with a warning. Anyone on that network could
  read it, the API key included. The iPhone refuses plain HTTP to any address outside your LAN. <!-- AmikaCore/Sources/AmikaCore/BridgeClient.swift -->
- **Open-Meteo**, when you ask her about the weather (the iPhone asks it directly), or with a Mac and Weather on (the
  Bridge asks it): your location rounded to about 1 km goes out and the forecast comes back; no account and no key.
  Weather data by Open-Meteo.com (CC BY 4.0). <!-- AmikaCore/Sources/AmikaCore/HandsWeather.swift; amika-watch-bridge/bridge/weather.py -->
- **Apple Maps (MapKit)**, only when you ask her for places near you or how long it takes to get somewhere: the words
  looked for and the area around your reduced-accuracy location go to Apple, as with the Maps app; nothing else of
  yours. She reads names, distances and times, and never starts navigation. <!-- AmikaPhone/Services/PhonePlaces.swift; AmikaCore/Sources/AmikaCore/HandsPlaces.swift -->
- **Wikipedia**, only when you ask her a quick fact: the words looked up go to Wikipedia's API, with a User-Agent that
  names only the app; no location, memory or identifier of yours. Its text is read out as Wikipedia's, never acted
  on. <!-- AmikaPhone/Services/PhoneFacts.swift; AmikaCore/Sources/AmikaCore/HandsFacts.swift -->
- **Bark**, only if you list it in `ALERT_CHANNELS`: alerts go to your own bark-server or the public `api.day.app`.
  With `BARK_ENCRYPTION_KEY` the whole alert is encrypted; on the public server without a key it says only "Amika" and
  the kind of alert. <!-- amika-watch-bridge/bridge/alerts.py; docs/BARK.md -->
- **Your own Home Assistant**, only if you set it up. The Bridge never talks to it and never holds its token: OpenAmika
  reaches it, with the token in OpenAmika's own config. Every action that changes a device waits for your Yes on the
  Watch. Its two read tools (what is on, the date and time) run without asking, as would a tool whose name marks it
  as a read (list, get, read, search, query, describe); the Bridge's config check refuses any other tool set to run on
  its own. With the Home switch on (off by default), her context says whether the home is connected. <!-- amika-watch-bridge/bridge/home.py; amika-watch-bridge/bridge/approvals.py; amika-watch-bridge/bridge/day_context.py -->

## Amika is an AI

Amika is an AI companion, not a human, not a therapist and not a medical professional. What she says about your
heart rate or health is not medical advice. Amika is for personal use by adults, not for children.

Amika reads what you say for signs of a crisis: a phrase list and a small screening model, both on your own devices
(the iPhone, and the Bridge's computer when one is paired; docs/CRISIS.md). When they flag a message, a card with free
helplines shows beside her reply. She learns nothing from that message, from what you said in the hour before it, or
from what you say until the next morning; what the hour before had taught her is taken back. To do that, your iPhone
keeps what a new fact replaced for 70 minutes (inside her memory file), and her brain on a paired Mac keeps it in
memory only. The Mac's live voice mode, which goes to OpenAmika, is not covered (docs/KNOWN_ISSUES.md). Our Story does
not quote a line the screening flags when the page is written. The words themselves are kept like the
rest of the conversation (the table above) until they age out or you use Delete All; whether they should be removed sooner is the owner's
open choice, so this may change. The screening misses some messages and flags some ordinary ones
(docs/KNOWN_ISSUES.md). It is not help. If you are in danger or thinking about hurting yourself, call your local
emergency number or a crisis line now.

## Our Story (the journal)

Each night around 9 pm the Bridge writes a page about your day with Amika (docs/STORY.md). A page **quotes your own
words**: up to 6 things you said to her and up to 5 Quick Ideas you saved that day, word for word (never a line the
crisis screening flags when the page is written), plus the types of
your workouts (only while Health Context is on) and how many messages needed a reply (counts only: never a sender or
subject). Pages are kept in `bridge.db` for as long as the "Keep pages" setting says (1 year unless you change it, 1
month to 10 years; Our Story > Keep pages), so your words stay that long even though the chat history itself keeps only
its newest 500 lines. Turning Health Context off stops new workouts from being written, but pages already written keep the workout types they name until the page is purged or you use Delete All. The page is written by Ollama on your PC, or is the plain list of facts when Ollama is off. The
log never holds a page's words. Delete All deletes every page, its postcard, the day's counters and the setting.
<!-- bridge/journal.py; AmikaPhone/Views/JournalView.swift -->

**Postcards** (off unless you set `COMFYUI_URL`): your own ComfyUI on this PC or your home network paints one picture
per page from fixed words (never your sentences). The Bridge keeps the picture with the page. ComfyUI also keeps its
own copy (`amika_postcard_*.png` in its output folder) and the job in its history. Delete All asks ComfyUI to forget
those jobs and deletes the `amika_postcard_*` files if you set `COMFYUI_OUTPUT_DIR`; without it the Bridge cannot reach
them: delete them from ComfyUI's output folder by hand. <!-- bridge/postcard.py -->
