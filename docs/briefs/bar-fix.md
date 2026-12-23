# bar-fix: make the product bar pass — setup, download, texting, Stop, background

Opus builds (R-013). The user (R-27801): "We need first a working product." crash-storm's product bar on build 47
(run 50885508426, seeds 27800/27801, simulator): 0 crashes and the crisis card passes (11-13 s), but:
- **setup**: stuck on "Her mind", which asks to download although the model file is already on disk;
- **download**: paused at 3%, no progress after Resume for 600 s;
- **texting/voice**: every reply is "I couldn't answer that just now" (likely because setup never completed, so her
  mind never loaded); turns 6-7 never ended;
- **background / stop and new message**: a turn never ended;
- **watch**: "iPhone not connected" for 600 s in paired simulators (may be a simulator limit).
crash-storm is re-running on build 51 and splitting each failure into app bug vs harness. You fix the app bugs.

## Steps (each gated, R-28900)

1. Reproduce on the lead with crash-storm's harness (stability.yml / its product-bar job; read its branch
   claude/v15-crash-storm and docs) or a smaller UI test of your own. For setup and download, read
   ModelDownloads / MindDownloadState / first-run's code paths and the run's logs: why a present, verified file is not
   seen, and why Resume makes no progress. Write the cause with file:line before changing anything.
2. Fix setup-sees-the-file and download Resume, each with a test that fails without the fix (unit + one UI test).
3. With her mind loaded, texting replies come from her mind; no turn is left without an end (bounded by MindBound);
   Stop and a new message mid-reply work; background mid-reply resumes or ends honestly.
4. Ask crash-storm (through the lead, in your final message) for a bar re-run on your branch; report per journey.

## Bars

- Every journey you touch passes on the simulator bar, with numbers; crisis still passes; 0 crashes.
- Coordinate: first-run owns setup screens' look and wording; crash-hunt owns MindBound/MindCut; don't rewrite theirs —
  fix the specific bug and say so. Crisis first (R-022). R-024, R-97200, lint_crash 0, full gate, one Compile per step.
