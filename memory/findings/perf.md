---
title: Perf
type: findings
---
# Perf

## F-perf-01 Latency lab: time to first voice (simulated, not measured on devices)
docs/PERF.md. Simulated with assumed delays (fake OpenAmika: brain 700 ms first sentence +450/sentence, TTS 120 ms + RTF 0.15, 3x2 s reply; WatchConnectivity 60 ms, 120 KB/s). /audio p50 3.6-4.6 s for 1-15 s utterances, 63-79% = waiting for whole reply + all TTS: misses spec 16.4's 2.5 s. Sentence-first lab prototype: 1.78/1.90/2.37/2.70 s (meets 2.5 s up to 10 s). Raw 48 KB/s mic PCM needs WatchConnectivity faster than that (not measured). Relay fixes D-20. CI job 'latency' gates p50 vs perf/budget.json (+10% +150 ms).

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->
