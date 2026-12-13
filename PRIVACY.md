# Privacy

Amika Watch is a personal app. It has no server of its own and no company behind it. Your Watch talks to your iPhone,
and your iPhone talks to the **Bridge** on your own PC. The Bridge talks to OpenAmika and Ollama on that PC, and to
your own Gmail or Outlook if you connect them. This page says what is kept, where, for how long, and how to delete it.
It describes the code on this branch. Where something is not built yet, it says so.

## What is collected, and what is not

- **Collected:** what you say (as audio, then as text), her replies, the mail you connect (sender, subject, a short
  snippet, never the body or attachments), photos when you ask her to look, your settings, and, only if you turn
  Health Context on, your latest heart rate, steps and workout.
- **Not kept:** your voice audio, photos, mail bodies and attachments. They stay in memory for the moment they are
  used and are never written to disk by Amika's code. Photos never go to your Photos library.
- **Not collected:** location (the apps do not read it; your time zone is sent with each turn), contacts, and
  anything for analytics. Your calendar is read on the iPhone only when you ask her about it, or when you turn
  Calendar on (see the table); Amika never changes it. There are no ads, no tracking and no crash-reporting service in the code.

## Where each kind of data lives

| Data | Where it lives | How long | How to delete |
|---|---|---|---|
| Your voice when you talk | Memory on the Watch, iPhone and Bridge; then OpenAmika's speech to text on your PC | One turn. The Bridge zeroes its copy after speech to text. | Nothing is kept. | <!-- bridge/app.py (/audio); AmikaWatch/Services/AudioManager.swift -->
| "Hey Amika" snippets (Always Listening, off by default) | Memory: Watch to iPhone, checked by on-device speech recognition | The check only | Nothing is kept; only counters, the speech gate's counts and timings, and your consent flag (Delete All clears them). | <!-- AmikaPhone/Services/WakeVerifier.swift; docs/ALWAYS_LISTENING.md -->
| What you say and her replies | Bridge: `bridge.db` (text, session id, time). iPhone: Chat's last 50 lines, and the turns answered on the iPhone waiting for her brain on the Mac (at most 50), in app files excluded from backup, readable after the first unlock. | Bridge: the newest 500 lines. iPhone: 7 days | Delete All | <!-- bridge/chat_history.py; AmikaPhone/Models/PhoneWiring.swift; AmikaPhone/Services/PhoneBrain.swift; AmikaPhone/Services/PhonePrivateFiles.swift -->
| Her memory of you | OpenAmika's own files on your PC | Until deleted | Delete All in live mode asks OpenAmika to wipe it. OpenAmika first copies it to `memory_f/backups/<id>`: delete that folder by hand. | <!-- bridge/openamika_wipe.py; bridge/data_lifecycle.py -->
| iPhone mic while her lite voice plays (barge-in, on by default when her voice is downloaded) | Memory on the iPhone: 256 ms chunks into Silero VAD on device | Seconds: only while her reply plays, plus 1 s | Nothing is kept: no audio, no text, no counts. Off: Settings > Lite Amika > "Stop her when I talk". | <!-- AmikaPhone/Services/LiteVoice.swift (BargeInListener); docs/LITE.md -->
| Model files: her voice (Kokoro), Silero VAD, her mind (downloaded once, with your consent) and the crisis screen. They hold no data about you. | Bridge: `MODEL_DIR`. iPhone: inside the app (bundled), or app storage (LiteModels, PhoneModels), excluded from backup, never sent anywhere. | Until deleted | Delete All and Delete Lite Data keep the iPhone's downloaded files by default, so they are not downloaded again; Settings > Her mind on this iPhone > "Keep downloaded model files" decides. Your consent to her mind's download always goes with Delete All, so it asks again. Delete `MODEL_DIR` by hand on the PC. | <!-- bridge/model_files.py; AmikaPhone/Services/LiteVoice.swift; AmikaPhone/Services/ModelDownloads.swift; AmikaCore/Sources/AmikaCore/ModelFetch.swift (ModelKeep) -->
| Amika's art (her look, made on your PC; not data about you) | PC: `ART_PACK_DIR` (never in git). iPhone and Watch: app storage (ArtPack), excluded from backup. Served only on your LAN or tailnet. | Until deleted, or two checks in a row find no art on the PC | Delete All or Settings > Amika > Remove Downloaded Art clears the iPhone and Watch copies. The PC keeps it, so the devices fetch it again at the next connection; to remove it for good, delete the folder on the PC. | <!-- bridge/art_pack.py; AmikaPhone/Services/ArtPackSync.swift; AmikaWatch/Services/ArtPackReceiver.swift; docs/ALIVE.md -->
| Reminders, timers and alarms she sets on the iPhone (Mac away, or the iPhone as her mind) | iPhone: its own notifications and AlarmKit alarms, and a list of up to 64 of them (time, kind, the words of the reminder) in an app file excluded from backup so she can list and cancel them. An alarm's notification shows "Alarm", not your words | Until it rings, you cancel it, or Delete All | Delete All removes the list, her alarms and timers, and her pending notifications | <!-- AmikaPhone/Services/PhoneHands.swift; AmikaCore/Sources/AmikaCore/Hands.swift (HandsLedger) -->
| Things that wait on you ("Needs you"): a reminder that rang, something Amika couldn't set, a question about your life she didn't know the answer to (your question, cut to 200 characters), and with a Mac paired, an approval | iPhone: one file, `needs-you.json`, in its private app files, excluded from backup. Your question's words never go into a notification while "Keep her words off the locked screen" is on; the Watch gets one-line titles only. Nothing is written for a crisis-flagged turn or the hour after one. | At most 7 days (something she couldn't set: 3 days; an approval: until it expires, then 24 hours) | Delete All removes the file; answering or dismissing an item removes it | <!-- AmikaCore/Sources/AmikaCore/NeedsYou.swift; docs/NEEDS_YOU.md -->
| Your calendar when you ask her about it (Mac away, or the iPhone as her mind) | Read on the iPhone with EventKit, read-only; the permission is asked the first time you ask | The turn only: her answer, like any reply, may be kept with her lite turns | Nothing of the calendar is kept; turn off access in iOS Settings > Privacy > Calendars | <!-- AmikaPhone/Services/PhoneHands.swift; AmikaCore/Sources/AmikaCore/HandsCalendar.swift -->
| Lite Amika turns (PC asleep) | iPhone (at most 50 turns), then the Bridge's chat history | Until sent to the Bridge | iPhone: Settings > Lite Amika > Delete Lite Data. Bridge: Delete All. | <!-- AmikaPhone/Models/PhoneModel.swift; bridge/lite_history.py -->
| Mail: sender, subject, snippet, how it was sorted | Bridge memory only; the iPhone's memory | Dropped once older than 24 hours | Delete All, or it ages out | <!-- bridge/messages.py; bridge/mail_sources.py -->
| The latest digest and her last line, on the Watch | Watch app storage: at most 10 threads (sender, subject, a snippet of at most 120 characters) | Until the next one replaces it | No Watch Delete All yet (in progress). Removing the app removes it. | <!-- AmikaWatch/ViewModels/WatchViewModel.swift; AmikaCore/Sources/AmikaCore/WCMessage.swift -->
| Complication and widgets: needs-reply count, up to two first names | Shared app storage and WidgetKit's timeline on the device | Until the next digest | No device Delete All yet (in progress) | <!-- Shared/PetStore.swift; AmikaCore/Sources/AmikaCore/ComplicationTimeline.swift -->
| Hourly line (time, count, first names, subjects; at most 300 characters) and its sound | iPhone and Watch app storage; notifications booked for the next 12 hours | Until 15 minutes past its hour. A delivered notification stays in Notification Center until you clear it. | Deleted by itself; never in device backups (D-39); clear old notifications yourself | <!-- AmikaPhone/Services/HourlyClipRenderer.swift; AmikaWatch/Services/HourlyVoiceClips.swift; docs/HOURLY.md -->
| Mute, snooze and done marks; muted sender addresses | `bridge.db` | Marks: 48 hours. Muted senders: until you unmute. | Delete All | <!-- bridge/messages.py -->
| Gmail and Outlook sign-in tokens | `bridge.db`, encrypted with `BRIDGE_TOKEN_KEY` from `.env`. Never on the iPhone or Watch. | Until you disconnect | `python -m bridge.connect disconnect gmail` (Google's token is also revoked) or `outlook`; Delete All | <!-- bridge/tokens.py; bridge/connect.py -->
| Photos for Look | Memory on the iPhone and the Bridge; the vision model you chose on your PC | Seconds. Wiped after the description. GPS and other metadata are removed first. | Nothing is kept. | <!-- bridge/vision.py; AmikaPhone/Services/PhoneServices.swift -->
| What she saw (the description) | iPhone memory; sent with your next turns as her context | Until the app closes or the next Look | Nothing is kept on the Bridge. | <!-- AmikaPhone/Models/PhoneModel.swift (lastLook); bridge/openamika.py -->
| Health: heart rate, steps, workout (Health Context, off by default; the apps do not read or send health yet) | Bridge memory, latest value only; added to her context | Used for 15 minutes; then dropped at the next purge, or at once when you turn Health Context off | Turn Health Context off, or Delete All. Your Health app data stays in Apple Health. | <!-- bridge/health_context.py; bridge/user_settings.py -->
| Quick Ideas | `bridge.db`; unsent ones wait on the Watch or iPhone | 30 days on the Bridge | Delete All | <!-- bridge/ideas.py; AmikaWatch/Interaction/QuickIdea.swift -->
| An answer you send to the iPhone (Send to Phone) | iPhone Chat (memory), the clipboard and a notification | Until replaced or cleared | Clear the notification; copy something else | <!-- AmikaPhone/Interaction/IdeaRelay.swift; AmikaPhone/Models/PhoneModel.swift -->
| Feedback; approvals (a reply waiting for your Yes); Amika Lab results (timings and counts) | `bridge.db` | 30 days; 24 hours; 90 days | Delete All | <!-- bridge/feedback.py; bridge/approvals.py; bridge/diagnostics.py -->
| Settings (quiet hours, switches) | iPhone and Watch app storage. The Bridge keeps a copy in `bridge.db` only if you set it through `/settings`; the iPhone does not send it yet. | Until you change them | Delete All resets the Bridge's copy. | <!-- bridge/user_settings.py; AmikaPhone/Models/PhoneModel.swift -->
| Persona summary (short excerpts of her persona and the name OpenAmika uses for you) | `bridge.db`; iPhone app storage | Until a newer copy replaces it | Delete All; Delete Lite Data | <!-- bridge/persona_cache.py; AmikaPhone/Models/PhoneModel.swift -->
| Bridge API key | PC: `.env`. iPhone: Keychain. Never on the Watch. | Until you change it | Put a new `BRIDGE_API_KEY` in `.env`; the old key stops working within seconds. | <!-- bridge/keys.py; AmikaPhone/Services/PhoneServices.swift -->
| Backups | `~/AmikaBackups` (or `BACKUP_DIR`): copies of `.env` and `bridge.db` | The newest 8 are kept | Delete the folders by hand. Delete All does not reach them yet. | <!-- backup.sh; bridge/data_lifecycle.py -->

Time limits are applied by the daily purge (at 03:00 and when the Bridge starts), so a row can outlive its limit by up
to a day. If you back up your iPhone, its app data and the Keychain item can be in that backup (docs/SECURITY.md, RT-12 and
RT-13). App data on an unlocked phone or Watch can be read by whoever holds it.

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
- **Hugging Face**, when the Bridge first fetches Lite Amika's voice files (after you tap "Download the Kokoro voice from
  your PC", or `python -m bridge.model_files fetch`): plain downloads of public files at pinned commits; nothing of
  yours is sent. <!-- bridge/model_files.py -->
- **Hugging Face**, only if you run the art tools, to download pinned model weights. Your reference image stays on
  your machine. <!-- art/generate.py; art/README.md -->
- **In progress, not on this branch:** Bark alerts (encrypted end to end when you set a key), weather from Open-Meteo
  with a rounded location only (D-37), and your own Home Assistant, where every action waits for your Yes (D-38).

## Delete All

Today, Delete All runs on the Bridge. The iPhone and Watch button is in progress. Run it on the PC (use your port and
key; the word `DELETE` is the confirmation):

```bash
curl -X DELETE http://127.0.0.1:8000/data -H "X-API-Key: <your key>" -H "Content-Type: application/json" -d '{"confirm":"DELETE"}'
```

It wipes every Bridge store (the tables and what is held in memory), compacts `bridge.db` and empties its write-ahead
log. In live mode it then asks OpenAmika to wipe her memory. The answer gives counts only. If a backup had `bridge.db`
open at that moment, some deleted text can stay in `bridge.db-wal` until the next purge: run it again. <!-- bridge/data_lifecycle.py; bridge/storage.py -->

It does not reach: your backups folder (decided in D-29: Delete All will delete it too; that change is not merged
yet), OpenAmika's own backup of her memory, `bridge.log` (no message text, but ids and times), your Gmail and Outlook
mailboxes, or Apple Health. On the iPhone, Settings > Lite Amika > Delete Lite Data clears what Lite Amika keeps.

There is no Export button yet. With the API key you can read your data from the Bridge: `GET /chat/history?limit=500`,
`GET /ideas`, `GET /settings`, and on the PC `python -m bridge.feedback`.

## Amika is an AI

Amika is an AI companion, not a human, not a therapist and not a medical professional. What she says about your
heart rate or health is not medical advice. Amika Watch is for personal use by adults, not for children.

Amika reads what you say for signs of a crisis: a phrase list and a small screening model, both on your own devices
(the iPhone, and the Bridge's computer when one is paired; docs/CRISIS.md). When they flag a message, a card with free
helplines shows beside her reply. On your iPhone she learns nothing from that message, and Our Story does not quote a line the
screening flags when the page is written. With a Mac paired, her brain on the Mac still learns from a message that
only the screening model flagged (not the phrase list); that is a known fault being fixed (docs/KNOWN_ISSUES.md). The words themselves are kept like the rest of the conversation (the table
above) until they age out or you use Delete All; whether they should be removed sooner is an open point
(docs/drafts/PRIVACY_phone_first.md, OPEN 1). The screening misses some messages and flags some ordinary ones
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
