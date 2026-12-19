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

## Step 2: the best router, tuned on dev

Tuned on dev only: the tool prompt (v1; v2 drops the "now" line, which models copied into slots; v3 also says
which item number "which" means), the request check (v2's description and made-up examples; v3's wider one), the
two thresholds, and the three ways. `--add-request` adds only the request check to an earlier run's turns (the
turns replay through the same session), so a tool prompt and a request check can be paired without asking the
tool calls again. Each model's row is its best setting with talk taken at most 2/102 (2%), from a sweep of the call
threshold (0 to 0.99) and the request threshold (0.3 to 0.95).

| setup | way | threshold / request | right tool, away | right tool, paired | right slots, away | talk taken | can't-do honest | wrong action on can't |
|---|---|---|---|---|---|---|---|---|
| the rules | rules | - | 207/309 (67.0%) | 213/309 (68.9%) | 171/195 (87.7%) | 0/102 (0.0%) | 19/28 (67.9%) | 0 |
| Granite 1B, tools v3 + request v2 (chosen) | model | 0.8 / 0.5 | 173/309 (56.0%) | 173/309 (56.0%) | 94/171 (55.0%) | 1/102 (1.0%) | 17/28 (60.7%) | 3 |
| Granite 1B, tools v3 + request v2 (chosen) | model_rules | 0.8 / 0.5 | 231/309 (74.8%) | 234/309 (75.7%) | 136/221 (61.5%) | 1/102 (1.0%) | 17/28 (60.7%) | 3 |
| Granite 1B, tools v3 + request v2 (chosen) | rules_model | 0.8 / 0.5 | 233/309 (75.4%) | 239/309 (77.3%) | 185/221 (83.7%) | 1/102 (1.0%) | 17/28 (60.7%) | 3 |
| Granite 1B, v2 | model | 0.9 / 0.5 | 177/309 (57.3%) | 177/309 (57.3%) | 109/175 (62.3%) | 2/102 (2.0%) | 18/28 (64.3%) | 1 |
| Granite 1B, v2 | model_rules | 0.9 / 0.5 | 235/309 (76.1%) | 238/309 (77.0%) | 151/225 (67.1%) | 2/102 (2.0%) | 18/28 (64.3%) | 1 |
| Granite 1B, v2 | rules_model | 0.9 / 0.5 | 234/309 (75.7%) | 240/309 (77.7%) | 187/222 (84.2%) | 2/102 (2.0%) | 18/28 (64.3%) | 1 |
| Granite 1B, v3 | model | 0.9 / 0.8 | 155/309 (50.2%) | 155/309 (50.2%) | 77/154 (50.0%) | 2/102 (2.0%) | 19/28 (67.9%) | 1 |
| Granite 1B, v3 | model_rules | 0.9 / 0.8 | 228/309 (73.8%) | 231/309 (74.8%) | 133/218 (61.0%) | 2/102 (2.0%) | 19/28 (67.9%) | 1 |
| Granite 1B, v3 | rules_model | 0.9 / 0.8 | 229/309 (74.1%) | 235/309 (76.1%) | 181/217 (83.4%) | 2/102 (2.0%) | 19/28 (67.9%) | 1 |
| BotPsy 0.8B, v1 + request v2 | model | 0.95 / 0.75 | 19/309 (6.1%) | 19/309 (6.1%) | 12/18 (66.7%) | 2/102 (2.0%) | 19/28 (67.9%) | 0 |
| BotPsy 0.8B, v1 + request v2 | model_rules | 0.95 / 0.75 | 212/309 (68.6%) | 218/309 (70.6%) | 170/200 (85.0%) | 2/102 (2.0%) | 19/28 (67.9%) | 0 |
| BotPsy 0.8B, v1 + request v2 | rules_model | 0.95 / 0.75 | 210/309 (68.0%) | 216/309 (69.9%) | 172/198 (86.9%) | 2/102 (2.0%) | 19/28 (67.9%) | 0 |
| LFM2.5 1.2B, v1 + request v2 | model | 0.95 / 0.95 | 49/309 (15.9%) | 49/309 (15.9%) | 14/48 (29.2%) | 2/102 (2.0%) | 19/28 (67.9%) | 0 |
| LFM2.5 1.2B, v1 + request v2 | model_rules | 0.95 / 0.95 | 209/309 (67.6%) | 215/309 (69.6%) | 147/197 (74.6%) | 2/102 (2.0%) | 19/28 (67.9%) | 0 |
| LFM2.5 1.2B, v1 + request v2 | rules_model | 0.95 / 0.95 | 210/309 (68.0%) | 216/309 (69.9%) | 171/198 (86.4%) | 2/102 (2.0%) | 19/28 (67.9%) | 0 |
| LFM3 1.7B (think closed), v2 | model | 0.99 / 0.95 | 125/309 (40.5%) | 125/309 (40.5%) | 72/125 (57.6%) | 3/102 (2.9%) | 19/28 (67.9%) | 0 |
| LFM3 1.7B (think closed), v2 | model_rules | 0.99 / 0.95 | 222/309 (71.8%) | 228/309 (73.8%) | 147/210 (70.0%) | 3/102 (2.9%) | 19/28 (67.9%) | 0 |
| LFM3 1.7B (think closed), v2 | rules_model | 0.99 / 0.95 | 222/309 (71.8%) | 228/309 (73.8%) | 180/210 (85.7%) | 3/102 (2.9%) | 19/28 (67.9%) | 0 |

- **Chosen for held-out:** Granite 4.0 1B, tool prompt v3 + request check v2, **rules first, the model when the rules
  take nothing**, call threshold **0.8**, request **0.5**. It keeps the rules' slots where the rules act (84% right
  slots against 62% model first), takes 1/102 talk lines on dev, and is +8.4 points over the rules on dev: on dev
  it already falls short of the +10 bar, so held-out is not expected to pass.
- Its cost on dev: can't-do honest 17/28 against the rules' 19/28, with 3 wrong actions on can't-do asks (the rules
  have 0). Phone timing is not measured; on Linux CPU (4 threads) the tool call plus the request check is a median
  2.2 s a turn (Granite v2 run), and llama-server's peak RSS is 2.5 GB (context 4096).
- The request check is what holds talk down: the call's token confidence alone does not (step 1). BotPsy's and
  LFM2.5's request checks do not separate talk from requests (at talk ≤ 2% they add 1 to 3 cases over the rules);
  LFM3 with its think block closed never gets to talk ≤ 2% and is the slowest (6.5 s a turn).
- The model-first-then-rules way scores about the same on right tool and worse on slots: the model's slots (times
  read from its spans) are right 55 to 67% of the time, the rules' 84 to 88%.
