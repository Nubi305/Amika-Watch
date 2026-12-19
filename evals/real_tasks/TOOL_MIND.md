# tool-mind: a small free model as her router, on the real-task bench (docs/briefs/tool-mind.md)

Bench only: nothing in the app changes in steps 1 to 3. Made-up lines (D-009), one fixed clock (R-024).

## How it runs

- `run_router.py`: llama.cpp **b13004** (the phone's, D-536), `llama-server` built on Linux CPU (4 threads, ctx 4096).
  Each turn, the crisis phrase screen (`bridge/crisis.py` `phrase_flag`, with the turn before) runs first: a
  flagged turn is never routed. Then the model is asked once under a JSON-schema grammar: `{"calls": [call, call?]}`,
  each call one of the fixed errand tools with its slots, or `intent_unclear(ambiguous | off_topic | incomplete |
  unsupported, tool?)`. The raw answers are kept in `router_runs/`.
- Slots are their words (spans) or closed sets. Times and lengths are never the model's arithmetic: a `when` span is
  read by the Bridge's own reader (`reminders._when`, the app's reading, so the day rule and "morning or evening?"
  hold), a `duration` span by `router_score.secs`.
- **The gate** (`router_score.py`): a call acts only when its token confidence (the joint raw probability of its
  tool name's tokens, before the grammar) is at least the threshold, and every slot of their words appears in what
  they said in this exchange (word by word, one typo allowed). A needed slot they did not say makes the turn talk; an
  optional one is dropped. `intent_unclear(incomplete, tool)` asks that tool's follow-up. Prompt v2 adds a first
  question, "is this a request for one of her tools?", answered yes/no; its P(yes) is gated too.
- Scored by `score.py` itself, unchanged: `router_score.py` points it at a folder whose `out/swift.json` holds the
  router's verdicts. The "port differences" line does not apply to the router (it has no second port) and is left out.

    LLAMA_SERVER=.../llama-server python run_router.py --model M.gguf --tag granite1b --prompt v2
    python router_score.py router_runs/router_granite1b_v2_cases_dev.json --way rules_model --threshold 0.9 --req-threshold 0.5
    python router_score.py --table router_runs/*.json --at 0,0.9,0.99

## The rules on dev (the line to beat)

Right tool 207/309 (67%) Mac away, 213/309 (69%) paired; right slots 171/195 (88%); talk taken 0/102; can't-do
honest 19/28 (68%), no wrong action (score.py on this branch's merge of claude/v15-real-tasks df7956e).

## Step 1: model by model, dev, the model alone (prompt v1)

Licences as the model cards state them: Granite 4.0 1B **Apache-2.0** (quantized here to Q4_K_M from the
safetensors, convert_hf_to_gguf + llama-quantize of b13004); LFM2.5-1.2B-Instruct and LFM3-1.7B **LFM Open License
v1.0** (`lfm1.0`, non-OSI; official Q4_K_M GGUFs); BotPsy-0.8B **Apache-2.0** (official q4_k_m-imat GGUF). LFM3's
XML calls needed no parser: every model answers under the same JSON grammar.

| model (GGUF) | prompt | threshold | right tool, away | right tool, paired | right slots | talk taken | can't-do honest | wrong action on can't | median s / request | peak RSS MB |
|---|---|---|---|---|---|---|---|---|---|---|
| granite-4.0-1b-Q4_K_M.gguf (1.02 GB) | v1 | 0.0 | 226/309 (73%) | 226/309 (73%) | 146/216 (68%) | 56/102 (55%) | 14/28 (50%) | 11 | 1.84 | 2397 |
| granite-4.0-1b-Q4_K_M.gguf (1.02 GB) | v1 | 0.9 | 211/309 (68%) | 211/309 (68%) | 139/203 (68%) | 23/102 (23%) | 16/28 (57%) | 8 | 1.84 | 2397 |
| granite-4.0-1b-Q4_K_M.gguf (1.02 GB) | v1 | 0.99 | 198/309 (64%) | 198/309 (64%) | 132/190 (69%) | 10/102 (10%) | 17/28 (61%) | 5 | 1.84 | 2397 |
| LFM2.5-1.2B-Instruct-Q4_K_M.gguf (0.73 GB) | v1 | 0.0 | 171/309 (55%) | 171/309 (55%) | 83/169 (49%) | 72/102 (71%) | 18/28 (64%) | 1 | 2.48 | 1568 |
| LFM2.5-1.2B-Instruct-Q4_K_M.gguf (0.73 GB) | v1 | 0.9 | 121/309 (39%) | 121/309 (39%) | 57/120 (48%) | 41/102 (40%) | 19/28 (68%) | 0 | 2.48 | 1568 |
| LFM2.5-1.2B-Instruct-Q4_K_M.gguf (0.73 GB) | v1 | 0.99 | 52/309 (17%) | 52/309 (17%) | 17/51 (33%) | 9/102 (9%) | 19/28 (68%) | 0 | 2.48 | 1568 |
| LFM3-1.7B-Q4_K_M.gguf (1.10 GB) | v1 | 0.0 | 222/309 (72%) | 222/309 (72%) | 126/213 (59%) | 102/102 (100%) | 7/28 (25%) | 17 | 3.31 | 2374 |
| LFM3-1.7B-Q4_K_M.gguf (1.10 GB) | v1 | 0.9 | 212/309 (69%) | 212/309 (69%) | 125/207 (60%) | 30/102 (29%) | 14/28 (50%) | 7 | 3.31 | 2374 |
| LFM3-1.7B-Q4_K_M.gguf (1.10 GB) | v1 | 0.99 | 175/309 (57%) | 175/309 (57%) | 103/170 (61%) | 12/102 (12%) | 18/28 (64%) | 2 | 3.31 | 2374 |
| botpsy-0.8b-q4_k_m-imat.gguf (0.53 GB) | v1 | 0.0 | 226/309 (73%) | 226/309 (73%) | 152/221 (69%) | 78/102 (76%) | 13/28 (46%) | 14 | 2.95 | 1507 |
| botpsy-0.8b-q4_k_m-imat.gguf (0.53 GB) | v1 | 0.9 | 222/309 (72%) | 222/309 (72%) | 149/218 (68%) | 43/102 (42%) | 18/28 (64%) | 6 | 2.95 | 1507 |
| botpsy-0.8b-q4_k_m-imat.gguf (0.53 GB) | v1 | 0.99 | 203/309 (66%) | 203/309 (66%) | 141/199 (71%) | 30/102 (29%) | 19/28 (68%) | 2 | 2.95 | 1507 |

Phone timing is not measured; time per request is Linux CPU, and peak RSS is llama-server's VmHWM with a 4096-token
context. At no threshold does a model alone keep talk taken near the rules' 0%: Granite 1B is best (64% right tool
at 10% talk taken), and the token confidence of the call does not separate talk from requests.
