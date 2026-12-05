# Learn cost runs

Changing this file in a push to a claude/ branch starts `.github/workflows/learn-cost.yml` (Linux only): her learn
call's cost on the phone's engine, a runner proxy (tools/learncost). One line per request.

- phone-turn round 5: first run
- phone-turn round 6: --stop-latency, a barge-in mid-prefill, 10 trials (f5de045)
