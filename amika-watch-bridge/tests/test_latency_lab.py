"""The latency lab's own pieces (docs/PERF.md): the slow fake OpenAmika, the lab Bridge, the report and CI gate."""
import asyncio
import base64
import json
import math
import sys
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from fakes.slow_openamika import SAMPLE_RATE, Delays, SlowOpenAmika, voice_pcm

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import latency_report  # noqa: E402
import sim_bridge  # noqa: E402

CONTEXT = {"time": "2026-12-01T15:00:00-05:00", "device": "watch"}


class VirtualTime:
    """sleep() advances a clock instead of waiting, so delays are checked exactly and instantly."""

    def __init__(self):
        self.now = 0.0
        self.sleeps: list[float] = []

    async def sleep(self, seconds):
        self.sleeps.append(seconds)
        self.now += seconds

    def clock(self):
        return self.now


def run(coro):
    return asyncio.run(coro)


def test_voice_is_24k_mono_pcm16_of_the_asked_length():
    assert len(voice_pcm(2.0)) == SAMPLE_RATE * 2 * 2
    assert len(voice_pcm(0.25)) == SAMPLE_RATE // 4 * 2


def test_stt_delay_grows_with_speech_length():
    t = VirtualTime()
    fake = SlowOpenAmika(Delays(stt_base_ms=100, stt_ms_per_audio_s=50), sleep=t.sleep, clock=t.clock)
    text = run(fake.transcribe(bytearray(SAMPLE_RATE * 2 * 4)))  # 4 s
    assert t.sleeps == [pytest.approx(0.3)] and "4.0 s" in text
    assert fake.last.stt_ms == pytest.approx(300)
    assert run(fake.transcribe(bytearray(1000))) == ""  # too short to hear


def test_whole_reply_waits_for_every_sentence_and_all_its_voice():
    t = VirtualTime()
    d = Delays(brain_first_sentence_ms=700, brain_next_sentence_ms=400, tts_base_ms=100, tts_rtf=0.2, reply_sentences=3,
               sentence_voice_s=1.0)
    fake = SlowOpenAmika(d, sleep=t.sleep, clock=t.clock)
    reply = run(fake.talk("hi", "", "s"))
    assert t.now == pytest.approx(0.7 + 0.4 + 0.4 + 3 * 0.3)
    assert fake.last.brain_ms == pytest.approx(1500) and fake.last.tts_ms == pytest.approx(900)
    assert len(base64.b64decode(reply.audio_base64)) == 3 * SAMPLE_RATE * 2
    assert reply.text.count("Sentence") == 3


def test_sentences_overlap_voice_with_the_brain():
    t = VirtualTime()
    d = Delays(brain_first_sentence_ms=700, brain_next_sentence_ms=400, tts_base_ms=100, tts_rtf=0.2, reply_sentences=3,
               sentence_voice_s=1.0)
    fake = SlowOpenAmika(d, sleep=t.sleep, clock=t.clock)

    async def collect():
        out = []
        async for index, text, voice in fake.talk_sentences("hi", "", "s"):
            out.append((index, round(t.now, 6), len(voice)))
        return out

    got = collect()
    out = run(got)
    # Brain ready at 0.7, 1.1, 1.5; each sentence's TTS takes 0.3 s once the brain has it and TTS is free.
    assert [o[1] for o in out] == [1.0, 1.4, 1.8]
    assert all(o[2] == SAMPLE_RATE * 2 for o in out)
    assert fake.last.brain_ms == pytest.approx(700) and fake.last.tts_ms == pytest.approx(300)


ZERO = Delays(stt_base_ms=0, stt_ms_per_audio_s=0, brain_first_sentence_ms=0, brain_next_sentence_ms=0, tts_base_ms=0, tts_rtf=0,
              reply_sentences=2, sentence_voice_s=0.5)


def test_real_bridge_audio_route_answers_with_the_fakes_voice(make_client, auth):
    client = make_client(openamika=SlowOpenAmika(ZERO))
    pcm = b"\x01\x00" * SAMPLE_RATE  # 1 s
    r = client.post("/audio", json={"session_id": "s", "audio_base64": base64.b64encode(pcm).decode(), "context": CONTEXT},
                    headers=auth)
    assert r.status_code == 200
    assert r.json()["transcript"] == "simulated transcript of 1.0 s"
    assert len(base64.b64decode(r.json()["audio_base64"])) == 2 * SAMPLE_RATE  # 2 sentences x 0.5 s x 2 bytes


def lab_client(delays=ZERO) -> TestClient:
    return TestClient(sim_bridge.build(delays))


def test_lab_bridge_reports_the_assumed_delays():
    client = lab_client()
    last = client.get("/sim/last").json()
    assert last["delays"]["reply_sentences"] == 2 and "brain first sentence" in last["assumed"]


def test_lab_stream_prototype_sends_transcript_sentences_then_done():
    client = lab_client()
    body = {"session_id": "s", "audio_base64": base64.b64encode(b"\x01\x00" * SAMPLE_RATE).decode(), "context": CONTEXT}
    assert client.post("/sim/audio-stream", json=body).status_code == 401  # the real key check still applies
    r = client.post("/sim/audio-stream", json=body, headers={"X-API-Key": sim_bridge.LAB_KEY})
    assert r.status_code == 200 and r.headers["content-type"].startswith("text/event-stream")
    blocks = [b for b in r.text.split("\n\n") if b]
    names = [b.split("\n")[0].removeprefix("event: ") for b in blocks]
    assert names == ["transcript", "sentence", "sentence", "done"]
    first = json.loads(blocks[1].split("\n")[1].removeprefix("data: "))
    assert first["index"] == 0 and len(base64.b64decode(first["audio_base64"])) == SAMPLE_RATE


def test_lab_delays_load_from_json(tmp_path):
    path = tmp_path / "d.json"
    path.write_text(json.dumps({"brain_first_sentence_ms": 1234, "not_a_field": 1}))
    assert sim_bridge.load_delays(str(path)).brain_first_sentence_ms == 1234
    assert sim_bridge.load_delays(None) == Delays()


def lab_result(totals: list[float | None], length=3.0, profile="ci") -> dict:
    runs = [{"utteranceS": length, "run": i, "totalMs": t, "sttMs": 100.0, "upRetransmits": 0, "downRetransmits": 0, "stalls": 0}
            for i, t in enumerate(totals)]
    return {"meta": {"note": "simulated, not measured on devices", "endpoint": "/audio", "profile": {"name": profile}, "seed": 1,
                     "profileSummary": "LINK", "assumedDelays": "DELAYS",
                     "policy": {"phoneTickSeconds": 0.25, "phoneRetransmitsReply": True}},
            "runs": runs}


def test_percentile_is_nearest_rank():
    values = list(range(1, 101))
    assert latency_report.percentile(values, 50) == 50
    assert latency_report.percentile(values, 95) == 95
    assert math.isnan(latency_report.percentile([], 50))


def test_report_states_it_is_simulated_with_the_assumptions():
    text = latency_report.report(lab_result([1000, 2000, None]), "t")
    assert "simulated, not measured on devices" in text and "LINK" in text and "DELAYS" in text
    assert "| 3 s | 3 | 1 | 0 | 0 | 1,000 | 2,000 | 2,000 |" in text


BUDGET = {"tolerance_pct": 10, "tolerance_ms": 100, "profiles": {"ci": {"p50_ms": {"3": 1000}, "max_hangs": 0}}}


def test_gate_passes_within_tolerance_and_fails_past_it():
    assert latency_report.check(lab_result([1150, 1190, 1200]), BUDGET) == []  # 1,190 <= 1,000 * 1.1 + 100
    problems = latency_report.check(lab_result([1250, 1260, 1270]), BUDGET)
    assert len(problems) == 1 and "p50 1,260 ms > 1,200 ms" in problems[0]


def test_gate_fails_on_a_turn_that_never_played_or_a_missing_budget():
    assert any("never played" in p for p in latency_report.check(lab_result([900, None, 900]), BUDGET))
    assert latency_report.check(lab_result([900], profile="other"), BUDGET) == ["no budget for profile other"]
    assert "no runs for 3 s" in latency_report.check(lab_result([900], length=1.0), BUDGET)[0]


def test_gate_exit_code(tmp_path, capsys):
    good, bad, budget = tmp_path / "good.json", tmp_path / "bad.json", tmp_path / "budget.json"
    good.write_text(json.dumps(lab_result([1000])))
    bad.write_text(json.dumps(lab_result([5000])))
    budget.write_text(json.dumps(BUDGET))
    assert latency_report.main([str(good), "--check", str(budget)]) == 0
    assert latency_report.main([str(bad), "--check", str(budget)]) == 1
    assert "REGRESSION" in capsys.readouterr().out


def test_stored_budget_covers_the_ci_profiles():
    budget = json.loads((ROOT / "perf" / "budget.json").read_text())
    assert {"ci", "ci-lossy"} <= set(budget["profiles"])
    for entry in budget["profiles"].values():
        assert set(entry["p50_ms"]) == {"1", "3", "10", "15"} and entry["max_hangs"] == 0


def test_gate_counts_a_reply_that_never_finished_as_a_hang():
    """Review B2: a reply that played but never reached its end passed the gate before."""
    result = lab_result([900, 900, 900])
    result["runs"][1]["replyFinished"] = False
    problems = latency_report.check(result, BUDGET)
    assert len(problems) == 1 and "1 hangs: 0 never played, 1 never finished" in problems[0]
    result["runs"][1]["replyFinished"] = True
    assert latency_report.check(result, BUDGET) == []


def test_gate_fails_when_one_utterance_reaches_the_bridge_twice():
    """Review B1."""
    result = lab_result([900, 900])
    result["runs"][0]["bridgeCalls"] = 2
    assert any("sent to the Bridge twice" in p for p in latency_report.check(result, BUDGET))


def test_report_says_which_watch_was_simulated():
    """Review non-blocking 5."""
    result = lab_result([900])
    result["meta"]["policy"].update(watchGapSkip=1.0, watchTickSeconds=0.5, watchKnowsTotal=True)
    text = latency_report.report(result, "t")
    assert "skips a voice gap after 1.0 s" in text and "0.5 s timer" in text and "a lost final too" in text
    assert "never skips a voice gap" in latency_report.report(lab_result([900]), "t")


def test_stored_budget_tolerance_catches_a_500_ms_regression():
    """Review non-blocking 3: CI matched the budget within about 8 ms, so +500 ms everywhere must fail."""
    budget = json.loads((ROOT / "perf" / "budget.json").read_text())
    for name, entry in budget["profiles"].items():
        for length, limit in entry["p50_ms"].items():
            slower = lab_result([limit + 500] * 3, length=float(length), profile=name)
            assert any("p50" in p for p in latency_report.check(slower, budget)), (name, length)


def test_the_shipped_apps_call_what_the_lab_models():
    """Review non-blocking 4: the gate runs the lab's model of PhoneModel and WatchViewModel, not the app code.
    This pins the calls the lab's "current" policy assumes, so the two cannot drift apart silently."""
    watch = (ROOT / "AmikaWatch" / "ViewModels" / "WatchViewModel.swift").read_text()
    phone = (ROOT / "AmikaPhone" / "Models" / "PhoneModel.swift").read_text()
    relay = (ROOT / "AmikaCore" / "Sources" / "AmikaSimKit" / "Relay.swift").read_text()
    # Review r3 B1: the Watch and the lab's shipped policy run the same AmikaCore type (ReplyVoiceQueue), on every
    # chunk and on the timer; neither keeps a drain loop of its own.
    queue = (ROOT / "AmikaCore" / "Sources" / "AmikaCore" / "ReplyVoiceQueue.swift").read_text()
    assert "private var voice = ReplyVoiceQueue()" in watch and "PlaybackBuffer" not in watch and "takePlayable" not in watch
    assert "playVoice(voice.drain(at: now))" in watch and "if voiceWanted, let step = voice.tick(at: now) { playVoice(step) }" in watch
    assert "var voice = ReplyVoiceQueue()" in relay and "voice.drain(at: t)" in relay and "voice.tick(at: t)" in relay
    assert "takePlayable(at: now, playsUntil: playsUntil" in queue and "buffer.missingChunks(at: now)" in queue
    assert "watchSkipsWhenDry: true" in relay
    assert "total: r.audioTotalChunks, at: now)" in watch  # watchKnowsTotal
    assert "Timer.scheduledTimer(withTimeInterval: 0.5" in watch and "watchTickSeconds: 0.5" in relay  # the Watch's timer
    assert "SentVoiceChunks()" in watch and "talk.audioStalled(at: now)" in watch
    # The Watch turn door's state lives in AmikaCore's WatchTurnDoor (moved from PhoneModel after round 53).
    door = (ROOT / "AmikaCore" / "Sources" / "AmikaCore" / "WatchTurnDoor.swift").read_text()
    assert "guard !finished.contains(chunk.id) else { return .finishedAlready }" in door  # phoneRemembersFinished
    assert "case .finishedAlready," in phone and "switch watchDoor.chunk(chunk, at: Date().timeIntervalSince1970) {" in phone
    assert "ChunkAssembler.iPhone(startedAt:" in door and "relay.retransmit(index: index)" in phone  # gapRequests, endProbe
    # watchAnnouncesTurn (audit 22.3-u6): said as soon as the microphone runs; watch-alive step 3 holds a refused one.
    assert "case .talkStart(" in phone and "sendUp(.talkStart(id: talkId, sessionId: sessionId, timestamp: now)" in watch
    mic_runs = watch.split("WatchPresence.shared.listeningStarted()", 1)[1]
    assert "self.sendTalkStart()" in mic_runs.split("self.sendCarried(id: id)", 1)[0]


def test_the_shipped_apps_upload_what_the_lab_models():
    """D-47: the lab's uplink defaults to a 16 kHz upload in 0.2 s chunks; the apps record, chunk and label it so."""
    mic = (ROOT / "AmikaWatch" / "Services" / "AudioManager.swift").read_text()
    phone = (ROOT / "AmikaPhone" / "Models" / "PhoneModel.swift").read_text()
    listening = (ROOT / "AmikaPhone" / "Services" / "PhoneAlwaysListening.swift").read_text()
    lite = (ROOT / "AmikaPhone" / "Services" / "LiteAmika.swift").read_text()
    relay = (ROOT / "AmikaCore" / "Sources" / "AmikaSimKit" / "Relay.swift").read_text()
    assert "sampleRate: Double(AudioFormat.uploadSampleRate)" in mic and "pending.count >= AudioFormat.uploadChunkBytes" in mic
    assert "sampleRate: Double(AudioFormat.replySampleRate)" in mic  # her voice stays 24 kHz
    assert "talkRates[chunk.id] = chunk.sampleRate" in phone and "sampleRate: sampleRate))" in phone
    assert "sampleRate: PhoneWakeCapture.sampleRate))" in phone and "static let sampleRate = AudioFormat.uploadSampleRate" in listening
    assert "LiteListener.transcribe(pcm, sampleRate: sampleRate)" in phone and "sampleRate: Double(sampleRate)" in lite
    assert "bytesPerSecond: Int = AudioFormat.uploadBytesPerSecond, chunkBytes: Int = AudioFormat.uploadChunkBytes" in relay


def test_the_watch_keeps_the_re_review_fixes():
    """Re-review N1-N4 (docs/reviews/v15-perf-r2.md on the lead), read from WatchViewModel: not compiled on Linux."""
    watch = (ROOT / "AmikaWatch" / "ViewModels" / "WatchViewModel.swift").read_text()
    assert "event(.audioPlaying(playsUntil: until))" in watch  # N1: Speaking on the first audio that plays
    # N2: text once per talk. watch-real: the reply receiver drops a duplicate part and finishes the text once.
    assert "guard !step.otherTurn, !step.duplicate else { return }" in watch and "} else if step.textNowFinal {" in watch
    start = watch.index("private func startListening()")
    body = watch[start:watch.index("private func stopListening()")]
    assert "voice = ReplyVoiceQueue()" in body and "replyFallback = false" in body and "replyTextFinal = false" in body  # N3
    assert "if voiceWanted, let step = voice.tick(at: now)" in watch  # N4: no draining after Stop
    # Review r3 B2: the mic stops whenever handle() says so, not only on the way to Thinking.
    assert "switch talk.recorderStop(mustStop: mustStopRecorder)" in watch and "case .discard:\n            _ = stopRecorder()" in watch
    assert "if voiceWanted {  // after Stop" in watch


def test_report_counts_voice_skipped_and_cut_in_time():
    """Re-review B1: the lab reports chunks of her voice skipped, and those of them that had come in time."""
    import latency_report as lr
    runs = [{"utteranceS": 3, "run": i, "totalMs": 1000.0, "upRetransmits": 0, "downRetransmits": 0, "stalls": 0,
             "replyFinished": True, "bridgeCalls": 1, "voiceSkipped": i, "skippedInTime": 1 if i == 2 else 0}
            for i in range(3)]
    summary = lr.summarize({"runs": runs})[3.0]
    assert (summary["skipped"], summary["skipped_in_time"]) == (3, 1)
    old = lr.summarize({"runs": [{k: v for k, v in r.items() if k not in ("voiceSkipped", "skippedInTime")} for r in runs]})[3.0]
    assert (old["skipped"], old["skipped_in_time"]) == (0, 0)  # an older lab file reads as none
    assert "skips a voice gap after 1.0 s once her queued voice ran out" in lr.watch_line(
        {"watchGapSkip": 1.0, "watchSkipsWhenDry": True, "watchTickSeconds": 0.5})
