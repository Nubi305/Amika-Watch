// The day-in-life driver (docs/DAY_IN_LIFE.md): reads one JSON command per line on stdin, runs it on the virtual
// Watch and iPhone (World.swift), prints what they did as JSON lines and then {"t":"done"}. The scenario
// (testkit/dayinlife) owns the clock: every command carries `now` (seconds since 1970).
import AmikaCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

func pcmOfWAV(_ data: Data) throws -> Data {
    let bytes = [UInt8](data)
    var at = 12
    while at + 8 <= bytes.count {
        let size = Int(bytes[at + 4]) | Int(bytes[at + 5]) << 8 | Int(bytes[at + 6]) << 16 | Int(bytes[at + 7]) << 24
        if bytes[at..<at + 4].elementsEqual("fmt ".utf8), at + 16 <= bytes.count {
            let rate = Int(bytes[at + 12]) | Int(bytes[at + 13]) << 8 | Int(bytes[at + 14]) << 16 | Int(bytes[at + 15]) << 24
            let channels = Int(bytes[at + 10]) | Int(bytes[at + 11]) << 8
            guard rate == AudioFormat.uploadSampleRate, channels == 1 else {  // D-47: what the Watch records and uploads
                throw Failure("the Watch records \(AudioFormat.uploadSampleRate) Hz mono; this WAV is \(rate) Hz, \(channels) channels")
            }
        }
        if bytes[at..<at + 4].elementsEqual("data".utf8) { return Data(bytes[(at + 8)..<min(at + 8 + size, bytes.count)]) }
        at += 8 + size + size % 2
    }
    throw Failure("no data chunk in the WAV file")
}

func write(_ object: [String: Any]) {
    let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data("{}".utf8)
    FileHandle.standardOutput.write(data + Data("\n".utf8))
}

nonisolated(unsafe) var world: World?

@MainActor func handle(_ command: [String: Any]) async throws {
    let name = command["cmd"] as? String ?? ""
    let now = Date(timeIntervalSince1970: command["now"] as? Double ?? 0)
    if name == "init" {
        guard let url = (command["bridge_url"] as? String).flatMap(URL.init(string:)), let key = command["api_key"] as? String else {
            throw Failure("init needs bridge_url and api_key")
        }
        world = try World(bridgeURL: url, apiKey: key, timezone: command["timezone"] as? String ?? "America/New_York",
                          timeout: command["timeout"] as? Double ?? 65, outDir: URL(fileURLWithPath: command["out_dir"] as? String ?? "."),
                          liteModel: command["lite_model"] as? Bool ?? true, run: command["run"] as? String ?? "day")
        return
    }
    guard let world else { throw Failure("init first") }
    switch name {
    case "launch":
        try await world.launch(now: now)
    case "set":
        if let on = command["health_context"] as? Bool { world.phone.settings.healthContext = on }
        if let on = command["voice"] as? Bool { world.phone.settings.voice = on }
        if let start = (command["quiet_start"] as? String).flatMap(ClockTime.init), let end = (command["quiet_end"] as? String).flatMap(ClockTime.init) {
            world.phone.settings.quietHours = QuietHours(enabled: true, start: start, end: end)
        }
        try await world.pushSettings(now: now)
    case "refresh":
        try await world.refresh(now: now, force: command["force"] as? Bool ?? false)
    case "hour":
        world.hour(now: now, tap: command["tap"] as? Bool ?? true, appOpen: command["app_open"] as? Bool ?? false)
    case "watch_state":
        world.watch.charging = command["charging"] as? Bool ?? false
        world.reportWatchState(now: now)
        emit("watch", "state", at: now, ["charging": world.watch.charging])
    case "talk":
        let wav = try Data(contentsOf: URL(fileURLWithPath: command["wav"] as? String ?? ""))
        try await world.talk(now: now, pcm: try pcmOfWAV(wav), session: command["session"] as? String ?? "day",
                             heardOnPhone: command["text"] as? String ?? "", name: command["name"] as? String ?? "talk")
    case "look":
        try await world.look(now: now, photo: try Data(contentsOf: URL(fileURLWithPath: command["photo"] as? String ?? "")))
    case "reply":
        guard let source = MessageSource(rawValue: command["source"] as? String ?? "") else { throw Failure("reply needs a source") }
        try await world.reply(now: now, threadId: command["thread_id"] as? String ?? "", source: source, text: command["text"] as? String ?? "",
                              saidYes: command["answer"] as? String == "yes")
    case "wrist_raise":
        try await world.consider(.morning, now: now, sleepMinutes: command["sleep_minutes"] as? Int)
    case "heart":
        let samples = (command["samples"] as? [[Double]] ?? []).compactMap { $0.count == 2 ? ($0[0], $0[1]) : nil }
        try await world.heart(now: now, samples: samples, steps: command["steps"] as? Double ?? 0, bpmNow: command["bpm"] as? Int ?? 0,
                             phoneAway: command["phone_away"] as? Bool ?? false)
    case "bedtime":
        world.bedtime(now: now)
    case "schedule":
        // The iPhone's Scheduled Tasks screen: a reminder the user sets up himself (not proactive).
        let task = try await world.client.createScheduledTask(ScheduledTaskCreate(cron: command["cron"] as? String ?? "",
                                                                                 prompt: command["prompt"] as? String ?? ""))
        emit("phone", "task_scheduled", at: now, ["id": task.id, "cron": task.cron, "prompt": task.prompt])
    case "delete_all":
        try await world.deleteAll(now: now)
    case "held":
        emit("watch", "held", at: now, ["strings": world.watch.held()])
        emit("phone", "held", at: now, ["strings": world.phone.held()])
    default:
        throw Failure("unknown command \(name)")
    }
}

while let line = readLine() {
    guard let command = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any] else {
        write(["t": "done", "ok": false, "error": "not a JSON object"])
        continue
    }
    if command["cmd"] as? String == "quit" { break }
    var result: [String: Any] = ["t": "done", "ok": true, "cmd": command["cmd"] as? String ?? ""]
    do {
        try await handle(command)
    } catch {
        result["ok"] = false
        result["error"] = "\(error)"
    }
    for event in emitted { write(event) }
    emitted.removeAll()
    write(result)
}
