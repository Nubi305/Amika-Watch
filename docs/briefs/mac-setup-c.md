# Task: mac-setup, continued (branch claude/v15-mac-setup-c, continues claude/v15-mac-setup)

The mac-setup session stopped (usage limit) with these asks open. Finish them in setup-mac.sh and its tests.

1. Her brain's readiness: read GET http://127.0.0.1:5202/api/evo/health ("mind_state": waiting | warming | ready,
   "warming_s", "persona_read"); the health line says "Her brain  warming  reading her persona, N s so far" or
   "ok  ready (read her persona in N s)". The restart you added (decided from /api/ps) goes, or stays only for
   mind_state "waiting" with Ollama and the model present. The Intel workflow step waits for "ready" (up to 5 min)
   before its Talks and prints how long that took.
2. Ollama server settings on an Intel Mac (docs/DECISIONS.md D-71, D-72): OLLAMA_KEEP_ALIVE=-1,
   OLLAMA_CONTEXT_LENGTH=4096, OLLAMA_NUM_PARALLEL=1 (measured: one slot, run 47012242010), set where the Ollama
   app or `ollama serve` reads them on macOS; and the Bridge's MAC_TIER=b-lite in its .env (bridge/ollama_options.py).
   Say exactly how each is set on macOS and how the user can check it; tests with fakes.
3. One dispatch of "setup-mac on Intel" on your branch: the three Talks after "ready", with their times.

Files: setup-mac.sh, its tests, .github/workflows/setup-mac-intel.yml, docs/INSTALL.md's Mac section.
Checked by: `.github/scripts/check_all.sh`, shellcheck, the Intel run's numbers.
