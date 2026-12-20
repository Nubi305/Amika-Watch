# Stability run requests (crash-storm)

A push to `claude/v15-crash-storm` that changes this file starts `.github/workflows/stability.yml` with the last line
that starts with `run:` (jobs, the app commit to test, the seed; `.github/scripts/storm_plan.py`).

- 2026-12-20 first proof: the real path on the lead 7cbec910 (before crash-hunt's fix); it should reproduce F-crash-27800
run: real-path app: 7cbec91045e167faac7a79bcde7b65375a354679 seed: 27800
