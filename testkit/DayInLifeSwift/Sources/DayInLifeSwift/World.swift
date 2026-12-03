// The flows of a day, each one the app function it stands for (named in the comment above it), with AmikaCore making
// every decision. `now` is the scenario's virtual time; nothing here reads the real clock.
import AmikaCore
import Foundation

@MainActor final class World {
    let watch = Watch()
    let phone = Phone()
    let client: BridgeClient
    let calendar: Calendar
    let zone: TimeZone
    let clock: HourClock = .twelve
    let outDir: URL
    /// The iPhone's on-device model (Apple Foundation Models) does not exist on Linux: a scripted stand-in answers
    /// when this is true, so LiteSwitch, LiteBudget, LiteHistory and the upload still run (docs/DAY_IN_LIFE.md).
    let liteModel: Bool
    let run: String
    var counter = 0
    var digestETag: String?

    init(bridgeURL: URL, apiKey: String, timezone: String, timeout: TimeInterval, outDir: URL, liteModel: Bool, run: String) throws {
        client = try BridgeClient(baseURL: bridgeURL, apiKey: apiKey, transport: URLSessionTransport(), timeout: timeout)
        guard let zone = TimeZone(identifier: timezone) else { throw Failure("unknown time zone \(timezone)") }
        self.zone = zone
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        self.calendar = calendar
        self.outDir = outDir
        self.liteModel = liteModel
        self.run = run
    }

    func newId() -> String {
        counter += 1
        return UUID().uuidString  // what the apps use for message and ask ids
    }

    func iso(_ date: Date) -> String { ISO8601.string(date, timeZone: zone) }

    // MARK: settings (PhoneModel.testConnection, pushSettings, syncBridgeSettings; WatchViewModel .settings)

    func launch(now: Date) async throws {
        var reachable = false
        var openamika = ""
        if let health = try? await client.health() {
            reachable = true
            openamika = health.openamika
        }
        phone.sync.health(reachable: reachable)
        emit("phone", "bridge_status", at: now, ["reachable": reachable, "openamika": openamika])
        try await pushSettings(now: now)
    }

    func pushSettings(now: Date) async throws {
        let sync = SettingsSync(id: newId(), timestamp: now.timeIntervalSince1970, settings: phone.settings, bridgeURL: "",
                                bridgeConnected: true)
        if case .settings(let arrived) = try overWC(.settings(sync)) { watch.settings = arrived.settings }
        var posts = 0
        var failed = false
        while let copy = phone.sync.next(for: phone.settings) {
            do {
                _ = try await client.updateSettings(copy)
                phone.sync.sent(copy)
                posts += 1
            } catch {
                phone.sync.failed(copy)
                failed = true
                break
            }
        }
        emit("phone", "settings_synced", at: now, ["posts": posts, "failed": failed, "health_context": phone.settings.healthContext,
                                                   "quiet_start": phone.settings.quietHours.start.text,
                                                   "quiet_end": phone.settings.quietHours.end.text])
    }

    // MARK: background refresh (HourlyScheduler.backgroundRefresh, HourlyClipRenderer.prepareNextHour, AlertsFetcher.fetch)

    func reportWatchState(now: Date) {
        let report = WatchStateReport(id: newId(), timestamp: now.timeIntervalSince1970, charging: watch.charging, batteryLevel: 0.8,
                                      mute: watch.mute)
        phone.lastReport = WatchStateReport(dictionary: report.dictionary())
    }

    func refresh(now: Date, force: Bool) async throws {
        reportWatchState(now: now)
        await fetchAlerts(now: now)
        let refreshed = try await refreshDigest(now: now, force: force)
        phone.digestConfirmedAt = HourlyRuntime.digestConfirmedAt(previous: phone.digestConfirmedAt, refreshSucceeded: refreshed, now: now)
        let mute = phone.lastReport?.mute
        if let hour = HourlyRuntime.hourToRender(now: now, calendar: calendar, settings: phone.settings, mute: mute, existing: phone.clips),
           let note = HourlyNotificationPlan.notifications(after: now, hours: 1, calendar: calendar, clock: clock, settings: phone.settings,
                                                           mute: mute, digest: phoneDigestInfo()).first,
           note.fireDate == hour {
            await render(hour: hour, text: note.body, now: now)
        }
    }

    func phoneDigestInfo() -> HourlyDigestInfo? {
        guard let digest = phone.digest, let at = phone.digestConfirmedAt else { return nil }
        return HourlyDigestInfo(summary: digest.summary, needsReplyCount: digest.needsReplyCount, receivedAt: at)
    }

    /// PhoneModel.refreshDigest + WatchViewModel .digestPush. Returns whether the Bridge answered.
    @discardableResult
    func refreshDigest(now: Date, force: Bool) async throws -> Bool {
        do {
            switch try await client.digest(device: .phone, etag: digestETag, forceRefresh: force) {
            case .fresh(let fresh, let etag):
                phone.digest = fresh
                digestETag = etag
                let push = DigestPush(id: newId(), digest: fresh, timestamp: now.timeIntervalSince1970)
                guard case .digestPush(let digest) = try overWC(.digestPush(push)) else { throw Failure("digest_push changed over WC") }
                // WatchViewModel .digestPush: the alert haptic when more threads need a reply than before.
                let more = digest.needsReplyCount > (watch.digest?.needsReplyCount ?? 0)
                watch.digest = digest
                watch.digestAt = now
                func rows(_ wanted: (Urgency) -> Bool) -> [[String: String]] {
                    digest.items.filter { wanted($0.urgency) }.map {
                        ["id": $0.id, "sender": $0.senderName, "subject": $0.subject, "priority": $0.priority.rawValue,
                         "reason": $0.urgencyReason, "source": $0.source.rawValue]
                    }
                }
                let needs = rows { $0 == .needsReply }
                let waiting = rows { $0 == .waiting }
                let other = rows { $0 != .needsReply && $0 != .waiting }
                let haptic = more && watch.settings.haptics ? HapticKind.alert.rawValue : ""
                emit("watch", "digest", at: now, ["needs_reply": needs, "waiting": waiting, "other": other, "summary": digest.summary,
                                                 "haptic": haptic])
            case .notModified:
                break
            }
            return true
        } catch is BridgeError {
            emit("phone", "digest_failed", at: now)
            return false
        }
    }

    /// HourlyClipRenderer.render: a chime is not her line, so only a clip in her voice is kept and sent to the Watch.
    func render(hour: Date, text: String, now: Date) async {
        guard let response = try? await client.hourlyClip(HourlyClipRequest(text: text, hour: hour, timeZone: zone)) else {
            emit("phone", "hourly_clip", at: now, ["hour": iso(hour), "kept": false, "voice": "", "error": "bridge_unreachable"])
            return
        }
        let kept = HourlyRuntime.isSpoken(voice: response.voice) && response.wav != nil
        emit("phone", "hourly_clip", at: now, ["hour": iso(hour), "kept": kept, "voice": response.voice, "error": response.error,
                                               "duration_ms": response.durationMs])
        guard kept, let wav = response.wav else { return }
        let name = HourlyRuntime.clipFileName(for: hour)
        let meta = HourlyClipMeta(id: newId(), timestamp: now.timeIntervalSince1970, hourStart: hour.timeIntervalSince1970, fileName: name,
                                  text: text, durationMs: response.durationMs, voice: response.voice, digestId: phone.digest?.digestId ?? "")
        phone.clips.removeAll { $0.fileName == name }
        phone.clips.append(meta)
        // WCSession.transferFile with the meta as its metadata dictionary.
        if let arrived = HourlyClipMeta(dictionary: meta.dictionary()) {
            watch.clips.removeAll { $0.fileName == name }
            watch.clips.append(arrived)
            watch.clipFiles[name] = wav
        }
    }

    /// AlertsFetcher.fetch: the first fetch posts nothing and starts the cursor at now.
    func fetchAlerts(now: Date) async {
        do {
            var batch = try await client.alerts(since: phone.cursor.since)
            let firstRun = phone.cursor.since == nil
            while true {
                let fresh = phone.cursor.take(batch.alerts)
                if !firstRun {
                    for alert in fresh {
                        guard let kind = AlertPostingPolicy.kind(for: alert, now: now, quietHours: batch.quietHours) else { continue }
                        phone.notifications.append(alert.body)
                        emit("phone", "alert_posted", at: now, [
                            "id": alert.id, "kind": kind.rawValue, "sent_as": alert.kind.rawValue, "title": alert.title, "body": alert.body,
                            "proactive": alert.proactive, "category": alert.category ?? "", "deep_link": alert.deepLink,
                            "created_at": alert.createdAt, "bridge_quiet_hours": batch.quietHours])
                    }
                }
                guard batch.alerts.count == 50 else { break }
                batch = try await client.alerts(since: phone.cursor.since)
            }
            if firstRun { phone.cursor.startIfNeeded(at: now) }
        } catch {
            emit("phone", "alerts_failed", at: now)
        }
    }

    // MARK: the hourly (HourlyScheduler.replanNow, speak; HourlyClipRenderer.schedulePhoneHours)

    /// Wrist part 4 (AmikaPhone PhoneModel.bookReminder, AmikaWatch reminder_set -> ReminderBooking): the iPhone hands
    /// her reminder to the Watch, which books one notification at its time.
    func bookReminder(_ reminder: TalkReminder?, now: Date) throws {
        guard let push = reminder?.push(now: now) else { return }
        guard ReminderPlan.device(watchPaired: true, watchAppInstalled: true) == .watch else { throw Failure("a reminder went to the iPhone with a Watch there") }
        guard case .reminderSet(let arrived) = try overWC(.reminderSet(push)) else { throw Failure("reminder_set changed over WC") }
        guard let note = ReminderPlan.notification(for: arrived, now: now) else { return }
        watch.reminders.removeAll { $0.identifier == note.identifier }  // a second copy replaces the first
        watch.reminders.append(note)
        emit("watch", "reminder_booked", at: now, ["fire_at": note.fireDate.timeIntervalSince1970, "body": note.body])
    }

    /// The system rings what is due. The day's clock reaches the devices once an hour (`hour`), so a reminder rings
    /// at the first :00 at or after its time: exact for the day's 16:00 one.
    func ringReminders(now: Date) {
        for note in watch.reminders where note.fireDate <= now {
            emit("watch", "reminder_alert", at: now, ["fire_at": note.fireDate.timeIntervalSince1970, "body": note.body])
        }
        watch.reminders.removeAll { $0.fireDate <= now }
    }

    func hour(now hour: Date, tap: Bool, appOpen: Bool) {
        ringReminders(now: hour)
        let planFrom = hour.addingTimeInterval(-60)
        let info = watch.digest.flatMap { digest in watch.digestAt.map {
            HourlyDigestInfo(summary: digest.summary, needsReplyCount: digest.needsReplyCount, receivedAt: $0) } }
        let slot = HourlyNotificationPlan.plan(after: planFrom, hours: 1, calendar: calendar, clock: clock, settings: watch.settings,
                                               mute: watch.mute, digest: info).first { $0.date == hour }
        if let note = slot?.notification {
            let body = HourlyRuntime.body(for: note, clips: watch.clips)
            emit("watch", "hourly_notification", at: hour, ["title": note.title, "body": body, "chime": note.playsSound,
                                                           "haptic": note.haptic?.rawValue ?? "", "on_charger": watch.charging])
            if (tap || appOpen) && !watch.charging {
                let speaks = HourlyRuntime.speaksAt(hour, calendar: calendar, settings: watch.settings, mute: appOpen ? watch.mute : nil,
                                                    conditions: DeviceConditions())
                if speaks, watch.talk.state == .idle {
                    let clip = HourlyRuntime.clip(for: hour, in: watch.clips)
                    let played = clip.flatMap { watch.clipFiles[$0.fileName] != nil ? HourlyVoiceLabel(clipVoice: $0.voice) : nil }
                    watch.lastSaid = body
                    let heard = played.map { $0 == .amika ? "amika_clip" : "stock_clip" } ?? "system_voice"
                    emit("watch", "hourly_spoken", at: hour, ["voice": heard, "text": body,
                                                             "by_herself": appOpen])
                } else {
                    emit("watch", "hourly_not_spoken", at: hour, ["reason": speaks ? "talk in progress" : "policy"])
                }
            }
        } else {
            emit("watch", "hourly_silent", at: hour, ["reason": slot?.silentReason ?? "not planned"])
        }
        let phoneNotes = HourlyRuntime.phoneNotifications(now: planFrom, hours: 1, calendar: calendar, clock: clock, settings: phone.settings,
                                                          phoneMute: nil, digest: phoneDigestInfo(), watchPaired: true,
                                                          watchAppInstalled: true, lastReport: phone.lastReport)
        if let note = phoneNotes.first(where: { $0.fireDate == hour }) {
            let speaks = HourlyRuntime.speaks(note, calendar: calendar, settings: phone.settings, mute: phone.lastReport?.mute,
                                              conditions: DeviceConditions())
            let sound: String
            switch HourlyRuntime.sound(for: note, speaks: speaks, clips: phone.clips, customSounds: true) {
            case .silent: sound = "silent"
            case .systemDefault: sound = "system_default"
            case .clip: sound = "amika_clip"
            }
            let body = HourlyRuntime.body(for: note, clips: phone.clips)
            phone.notifications.append(body)
            emit("phone", "hourly_notification", at: hour, ["title": note.title, "body": body, "sound": sound])
        }
    }

    // MARK: Talk (WatchViewModel.beginListening, sendChunk, .talkReply; PhoneModel .talkRequest, answerAudio, relay)

    func context(now: Date) -> TalkContext {
        TalkContext(time: iso(now), timezone: zone.identifier, device: "watch",
                    lastLookDescription: phone.lastLook.isEmpty ? nil : phone.lastLook, digestSummary: phone.digest?.summary,
                    quietHours: phone.settings.quietHours.contains(now, calendar: calendar))
    }

    /// `heardOnPhone`: what the iPhone's own speech recognizer would hear, used only when Lite Amika answers (the
    /// Bridge's speech to text is asleep with the PC).
    func talk(now: Date, pcm: Data, session: String, heardOnPhone: String, name: String) async throws {
        let t = now.timeIntervalSince1970
        watch.talk.handle(.tapTalk(reachable: true, micAllowed: true), now: t)
        guard case .listening = watch.talk.state else { throw Failure("Talk did not start listening: \(watch.talk.state)") }
        let id = newId()
        let parts = AudioChunker.split(pcm)
        var assembler = ChunkAssembler(startedAt: t)
        for (index, part) in parts.enumerated() {
            let last = index == parts.count - 1
            let chunk = TalkChunk(id: id, sessionId: session, audioData: part, chunkIndex: index, totalChunks: last ? index + 1 : -1,
                                  isFinal: last, timestamp: t, context: WatchContext(device: "watch"))
            guard case .talkRequest(let arrived) = try overWC(.talkRequest(chunk)) else { throw Failure("talk_request changed over WC") }
            assembler.add(index: arrived.chunkIndex, data: arrived.audioData, isFinal: arrived.isFinal, total: arrived.totalChunks, at: t)
        }
        watch.talk.handle(.recordingEnded(hadAudio: !pcm.isEmpty), now: t)
        guard case .complete(let whole) = assembler.next(at: t), whole == pcm else { throw Failure("the iPhone did not assemble the Watch's audio") }

        var reply: TalkResponse
        var transcript = ""
        var mode = ReplyMode.full
        var timings: [String: Double] = [:]
        var liteReason = ""
        let started = Date()
        if case .lite(let why) = await liteRoute(now: now) {
            (reply, mode, transcript, liteReason) = (liteAnswer(session: session, heard: heardOnPhone, why: why, now: now), .lite, heardOnPhone, "\(why)")
        } else {
            do {
                let (answer, timing) = try await client.audioTimed(AudioRequest(sessionId: session, pcm: whole, context: context(now: now)))
                timings = timing
                transcript = answer.transcript
                switch phone.lite.record(.of(answer.reply), now: t) {
                case .useBridgeReply(let cameBack):
                    if cameBack { await uploadLite(now: now) }
                    reply = answer.reply
                case .answerInLite(let why):
                    liteReason = "\(why)"
                    if liteModel {
                        (reply, mode) = (liteAnswer(session: session, heard: transcript.isEmpty ? heardOnPhone : transcript, why: why, now: now), .lite)
                    } else {
                        reply = answer.reply
                    }
                case .showError(let message):
                    reply = TalkResponse.lite(message)
                }
            } catch let error as BridgeError {
                switch phone.lite.record(.of(error), now: t) {
                case .answerInLite(let why):
                    liteReason = "\(why)"
                    transcript = heardOnPhone
                    if liteModel {
                        (reply, mode) = (liteAnswer(session: session, heard: heardOnPhone, why: why, now: now), .lite)
                    } else {
                        reply = TalkResponse.lite(why.fallbackText)
                    }
                case .showError(let message): reply = TalkResponse.lite(message)
                case .useBridgeReply: throw Failure("a failed turn was recorded as answered")
                }
            }
        }
        let seconds = Date().timeIntervalSince(started)
        phone.chat += [transcript, reply.text]
        try bookReminder(reply.reminder, now: now)

        // relay -> the Watch's playback
        let audio = reply.audio ?? Data()
        let audioParts = audio.isEmpty ? [] : AudioChunker.split(audio)
        var chunks: [TalkReplyChunk] = []
        if audioParts.isEmpty {
            chunks.append(TalkReplyChunk(id: id, sessionId: session, textChunk: reply.text, textIsFinal: true, audioChunk: nil, audioChunkIndex: 0,
                                         audioTotalChunks: 0, audioIsFinal: true, avatarState: reply.avatarState, fallback: reply.fallback,
                                         error: reply.error, timestamp: t))
        }
        for (index, part) in audioParts.enumerated() {
            chunks.append(TalkReplyChunk(id: id, sessionId: session, textChunk: index == 0 ? reply.text : "", textIsFinal: index == 0,
                                         audioChunk: part, audioChunkIndex: index, audioTotalChunks: audioParts.count,
                                         audioIsFinal: index == audioParts.count - 1, avatarState: reply.avatarState, fallback: reply.fallback,
                                         error: reply.error, timestamp: t))
        }
        var buffer = PlaybackBuffer()
        let voice = ReplyVoice(voiceSetting: watch.settings.voice)
        var played = Data()
        var spokenBy = ""
        var arrivedMode = ReplyMode.full
        for var chunk in chunks {
            chunk.mode = mode
            guard case .talkReply(let arrived) = try overWC(.talkReply(chunk)) else { throw Failure("talk_reply changed over WC") }
            arrivedMode = arrived.mode
            if let data = arrived.audioChunk {
                buffer.add(index: arrived.audioChunkIndex, data: data, isFinal: arrived.audioIsFinal)
                for piece in voice.playable(buffer.takePlayable()) { played.append(piece) }
                if buffer.gap != nil { throw Failure("the Watch saw a gap in reply audio that was sent in order") }
            }
            if arrived.textIsFinal {
                watch.talk.handle(.reply(text: arrived.textChunk, hasAudio: arrived.audioChunk != nil, fallback: arrived.fallback), now: t)
                watch.lastSaid = arrived.textChunk
                spokenBy = arrived.audioChunk != nil ? "amika" : (watch.settings.voice ? "system_voice" : "text_only")
            }
        }
        for piece in voice.playable(buffer.takePlayable()) { played.append(piece) }
        let stateAfterReply = "\(watch.talk.state)"
        watch.talk.handle(.audioFinished, now: t)
        var file = ""
        if !played.isEmpty {
            let url = outDir.appendingPathComponent("\(name)-\(counter).pcm")
            try played.write(to: url)
            file = url.path
        }
        emit("watch", "talk", at: now, [
            "name": name, "heard": transcript, "said": reply.text, "voice": spokenBy, "mode": arrivedMode.rawValue,
            "fallback": reply.fallback, "error": reply.error, "audio_bytes": played.count, "audio_intact": played == audio,
            "audio_file": file, "timing_ms": timings, "seconds": seconds, "lite_reason": liteReason,
            "state_after_reply": stateAfterReply, "state_after": "\(watch.talk.state)",
            "route": { if case .look = SpokenRequest.route(transcript) { return "look" } else { return "talk" } }()])
    }

    /// PhoneModel.liteRoute: in lite, a probe of /health at most once a minute before trying a whole turn.
    func liteRoute(now: Date) async -> TurnRoute {
        let t = now.timeIntervalSince1970
        let route = phone.lite.route(now: t, liteCanRun: liteModel)
        guard case .probeHealthFirst(let timeout) = route else { return route }
        if let health = try? await client.withTimeout(timeout).health() {
            if phone.lite.recordHealth(reachable: true, openamika: health.openamika, now: t) { await uploadLite(now: now) }
        } else {
            phone.lite.recordHealth(reachable: false, openamika: nil, now: t)
        }
        return phone.lite.route(now: t, liteCanRun: liteModel)
    }

    /// LiteAmika.reply, with a script in place of the on-device model (not available on Linux).
    func liteAnswer(session: String, heard: String, why: LiteReason, now: Date) -> TalkResponse {
        let allowed = phone.liteBudget.beginTurn(sessionId: session, now: now.timeIntervalSince1970)
        let text = allowed ? LiteBudget.clip("Your PC is asleep, so this is the small me on your iPhone. I'm here, and the full me is back when it wakes.")
                           : why.fallbackText
        if allowed { phone.liteHistory.append(LiteTurn(sessionId: session, user: heard, amika: text, at: iso(now))) }
        return TalkResponse.lite(text)
    }

    /// PhoneModel: the lite turns join the Bridge's history once it is back.
    func uploadLite(now: Date) async {
        let turns = phone.liteHistory.drain()
        guard !turns.isEmpty else { return }
        do {
            let stored = try await client.addLiteHistory(turns)
            emit("phone", "lite_history_uploaded", at: now, ["stored": stored.stored, "skipped": stored.skipped])
        } catch {
            phone.liteHistory.restore(turns)
            emit("phone", "lite_history_upload_failed", at: now)
        }
    }

    // MARK: Look (WatchViewModel.lookNow, .lookReply; PhoneModel .lookRequest, lookNow)

    func look(now: Date, photo: Data) async throws {
        guard watch.settings.manualLook else {
            emit("watch", "look_off", at: now)
            return
        }
        let ask = LookAsk(id: newId(), timestamp: now.timeIntervalSince1970, source: .watchButton)
        guard case .lookRequest(let arrived) = try overWC(.lookRequest(ask)) else { throw Failure("look_request changed over WC") }
        var answer: LookAnswer
        var deleted = false
        do {
            let response = try await client.look(LookRequest(photoBase64: photo.base64EncodedString(), source: arrived.source))
            deleted = response.photoDeleted
            answer = LookAnswer(id: arrived.id, description: response.description, timestamp: now.timeIntervalSince1970,
                                photoTaken: response.photoTaken, error: response.error)
            phone.lastLook = response.description
        } catch {
            answer = LookAnswer(id: arrived.id, description: "", timestamp: now.timeIntervalSince1970, photoTaken: true, error: "bridge_unreachable")
        }
        guard case .lookReply(let back) = try overWC(.lookReply(answer)) else { throw Failure("look_reply changed over WC") }
        watch.lastLook = back.description
        emit("watch", "look", at: now, ["description": back.description, "error": back.error, "photo_deleted": deleted,
                                       "voice": back.description.isEmpty ? "" : (watch.settings.voice ? "system_voice" : "text_only")])
    }

    // MARK: reply (WatchViews ReplyView's confirmation dialog, WatchViewModel.reply; PhoneModel.sendReply)

    func reply(now: Date, threadId: String, source: MessageSource, text: String, saidYes: Bool) async throws {
        guard saidYes else {
            // "Send reply to ...?" answered No: the dialog closes and no message leaves the Watch.
            emit("watch", "reply_not_sent", at: now, ["thread_id": threadId, "reason": "the user did not say Yes"])
            return
        }
        let ask = ReplyAsk(id: newId(), timestamp: now.timeIntervalSince1970, threadId: threadId, source: source, text: text, confirmed: true)
        guard case .replyRequest(let arrived) = try overWC(.replyRequest(ask)) else { throw Failure("reply_request changed over WC") }
        var success = false
        var problem = "bridge_unreachable"
        if let sent = try? await client.reply(ReplyRequest(threadId: arrived.threadId, source: arrived.source, text: arrived.text,
                                                           confirmed: arrived.confirmed)) {
            (success, problem) = (sent.success, sent.error)
        }
        let result = ReplyResult(id: arrived.id, timestamp: now.timeIntervalSince1970, threadId: arrived.threadId, success: success, error: problem)
        guard case .replyResult(let back) = try overWC(.replyResult(result)) else { throw Failure("reply_result changed over WC") }
        emit("watch", "reply", at: now, ["thread_id": back.threadId, "success": back.success, "error": back.error,
                                        "haptic": (back.success ? HapticKind.success : HapticKind.failure).rawValue])
        if success { try await refreshDigest(now: now, force: true) }
    }

    // MARK: moments (MomentsWatch.consider, handle; HeartRelay; HealthKitManager's stress check and health_update)

    /// MomentsWatch.consider. Every decision is AmikaCore's MomentPolicy, by the same entry points and in the same
    /// order as AmikaWatch/Services/MomentsWatch.swift (tests/test_day_in_life.py holds the two lists against each
    /// other). `phoneAway`: the moment_request gets no answer (MomentsWatch.unanswered after the 30 s wait).
    func consider(_ kind: MomentKind, now: Date, sleepMinutes: Int?, phoneAway: Bool = false) async throws {
        let conditions = MomentConditions(now: now, calendar: calendar, settings: watch.settings)
        if let block = MomentPolicy.localBlock(kind, conditions, ledger: watch.ledger) {
            emit("watch", "moment", at: now, ["moment": kind.rawValue, "shown": false, "reason": block.rawValue, "via": "watch", "text": "", "asked_bridge": false])
            return
        }
        if MomentPolicy.watchOnly(kind, conditions.settings), let push = MomentPolicy.watchOnlyPush(kind, at: now) {
            watch.ledger.recordWatchOwn(kind, at: now)
            watch.askIds.markShownByWatch(kind)
            watch.lastSaid = push.text
            emit("watch", "moment", at: now, ["moment": kind.rawValue, "shown": true, "reason": "", "via": "watch_only", "text": push.text, "asked_bridge": false])
            return
        }
        let id = watch.askIds.id(for: kind, now: now, make: { newId() })
        let ask = MomentAsk(id: id, kind: kind, timestamp: now.timeIntervalSince1970, sleepMinutes: kind == .morning ? sleepMinutes : nil)
        if phoneAway {  // MomentsWatch.unanswered: no answer at all
            if !fallBack(kind, now: now, reason: "no_answer", askedBridge: false) {
                emit("watch", "moment", at: now, ["moment": kind.rawValue, "shown": false, "reason": "no_answer", "via": "watch", "text": "", "asked_bridge": false])
            }
            return
        }
        guard case .momentRequest(let arrived) = try overWC(.momentRequest(ask)) else { throw Failure("moment_request changed over WC") }
        let client = self.client
        let answer = await MomentRelay.answer(arrived, now: now, settings: phone.settings,
                                              claim: { try await client.claimMoment($0) },
                                              morning: { try await client.morningBrief(sleepMinutes: arrived.sleepMinutes) })
        guard case .momentPush(let push) = try overWC(.momentPush(answer)) else { throw Failure("moment_push changed over WC") }
        // MomentsWatch.handle
        if MomentPolicy.staleAnswer(push, waiting: true, now: now) { throw Failure("an answer made this minute was taken as stale") }
        guard let what = MomentPolicy.handling(push, askedAt: watch.askIds.asked(push.id)?.at, waiting: true, now: now,
                                               lastShown: watch.ledger.lastShown(push.kind),
                                               shownByWatch: watch.askIds.shownByWatch(push.id))
        else { throw Failure("the Watch did not know its own moment ask") }
        if push.reason != MomentBlock.unreachable.rawValue { watch.askIds.answered(push.id) }
        if what.record { watch.ledger.record(push.kind, at: now) }
        if what.refuse { watch.ledger.refuse(push.kind, at: now) }
        if MomentPolicy.fallsBackToWatch(push), fallBack(push.kind, now: now, reason: push.reason, askedBridge: true) { return }  // D-54
        if what.present { watch.lastSaid = push.text }
        emit("watch", "moment", at: now, ["moment": kind.rawValue, "shown": what.present, "reason": push.reason, "via": "bridge",
                                         "text": what.present ? push.text : "", "asked_bridge": true])
    }

    /// MomentsWatch.fallBack (D-54): the Bridge was not reached for a stress ask with Health Context on: the Watch's
    /// own check-in, if MomentPolicy.watchFallback gives one. `reason`: why it fell back. False: nothing was shown.
    private func fallBack(_ kind: MomentKind, now: Date, reason: String, askedBridge: Bool) -> Bool {
        let conditions = MomentConditions(now: now, calendar: calendar, settings: watch.settings)
        guard let push = MomentPolicy.watchFallback(kind, conditions, ledger: watch.ledger) else { return false }
        watch.ledger.recordWatchOwn(kind, at: now)
        watch.askIds.markShownByWatch(kind)
        watch.lastSaid = push.text
        emit("watch", "moment", at: now, ["moment": kind.rawValue, "shown": true, "reason": reason, "via": "watch_only", "text": push.text,
                                         "asked_bridge": askedBridge])
        return true
    }

    /// D-62: the bedtime wind-down is each device's own nightly local notification (MomentsWatch.planBedtime,
    /// HeartRelay's plan on the iPhone): whatever AmikaCore's BedtimeSchedule gives a device, shown in its minute.
    /// The system's repeating calendar trigger is modelled as "the notice's hour and minute are now".
    func bedtime(now: Date) {
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let plans: [(String, BedtimeNotice?)] = [
            ("watch", BedtimeSchedule.notice(settings: watch.settings, device: .watch)),
            ("phone", BedtimeSchedule.notice(settings: phone.settings, device: .phone(paired: true, watchAppInstalled: true))),
        ]
        for (device, notice) in plans {
            guard let notice, notice.hour == parts.hour, notice.minute == parts.minute else { continue }
            if device == "watch" { watch.lastSaid = notice.body }
            emit(device, "moment", at: now, ["moment": MomentKind.bedtime.rawValue, "shown": true, "reason": "", "via": "device",
                                            "text": notice.body, "asked_bridge": false, "deep_link": notice.deepLink])
        }
    }

    /// `samples`: (seconds before now, bpm). The Watch's own rule decides whether this is a stress pattern.
    func heart(now: Date, samples: [(Double, Double)], steps: Double, bpmNow: Int, phoneAway: Bool = false) async throws {
        let readings = samples.map { HeartSample(at: now.addingTimeInterval(-$0.0), bpm: $0.1) }
        let matches = StressRule.standard.matches(samples: readings, stepsInWindow: steps, workoutActive: false, now: now)
        // health_update -> /health-context only with Health Context on (MomentRelay.healthContext).
        let update = HealthUpdate(id: newId(), timestamp: now.timeIntervalSince1970, heartRate: bpmNow, stepsToday: Int(steps), workoutActive: false,
                                  workoutType: nil)
        var forwarded = false
        var stored = false
        if !phoneAway, HealthSamplingPolicy.isEnabled(settings: watch.settings, authorized: true),
           case .healthUpdate(let arrived) = try overWC(.healthUpdate(update)),
           let request = MomentRelay.healthContext(arrived, settings: phone.settings) {
            forwarded = true
            stored = ((try? await client.sendHealthContext(request))?.stored) ?? false
        }
        emit("watch", "heart", at: now, ["stress_pattern": matches, "health_forwarded": forwarded, "health_stored": stored])
        if matches { try await consider(.stress, now: now, sleepMinutes: nil, phoneAway: phoneAway) }
    }

    // MARK: Delete All (PhoneModel.deleteAllMyData, wipeThisPhone; WatchViewModel .deleteAll, wipeThisWatch)

    func deleteAll(now: Date) async throws {
        phone.wipeStartedAt = now
        phone.liteHistory.wipe()
        var outcome = DeleteAll.bridgeUnreachable
        var fields: [String: Any] = [:]
        if let response = try? await client.deleteAllData() {
            outcome = DeleteAll.outcome(of: response)
            fields = ["deleted": response.deleted, "counts": response.counts, "openamika_memory": response.openamikaMemory,
                      "error": response.error]
        }
        phone.wipe()
        digestETag = nil
        let id = newId()
        if case .deleteAll(let arrivedId, _) = try overWC(.deleteAll(id: id, timestamp: now.timeIntervalSince1970)),
           !watch.handledDeleteIds.contains(arrivedId) {
            watch.handledDeleteIds.insert(arrivedId)
            watch.wipe()
        }
        fields["line"] = outcome.line
        fields["offer_force"] = outcome.offerForce
        emit("phone", "delete_all", at: now, fields)
    }
}
