---
title: Audio
type: findings
---
# Audio

## F-audio-01 D-47 upload rate travels in audio_format
D-47 implemented in f3e9cf0 (claude/v15-perf): uploads 16 kHz PCM16 in 6,400-byte chunks (AudioFormat.upload*), replies 24 kHz (AudioFormat.reply*; old sampleRate/bytesPerSecond = reply). The rate is carried in the existing audio_format string (pcm16_16k_mono) on talk_request and POST /audio, not a new field: request fixtures' model_dump equality stays intact and an older Bridge 422s a 16 kHz upload instead of mis-hearing it. Missing/pcm16_24k_mono = 24 kHz. Bridge transcribe(pcm, sample_rate=) sends the WAV at that rate unconverted. UtteranceRecorder default stays 24 kHz (existing WakeWord tests); PhoneWakeCapture passes the upload rate. Lab default upload is 16 kHz; budget re-recorded.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->
