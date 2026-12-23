# her-skills step 1: her hands brain, chosen by numbers

The brief: `docs/briefs/her-skills.md` step 1. Free models only (R-001). Every line in these sets is made up (D-009);
one fixed clock, Tue 2026-12-01 13:05 UTC (R-024). Numbers measured on Linux CPU (4 threads, llama.cpp b13004),
**not on a phone**: phone speed and memory are "not measured" below.

## Score another model as her hands brain (for mind-up and anyone else)

Any GGUF with a chat template that llama.cpp's `llama-server` runs (b13004 here): the planner, the request check and
the guards stay the same, only `--model` changes. Python with `amika-watch-bridge/requirements.txt` installed.

    export LLAMA_SERVER=/path/to/llama.cpp/build/bin/llama-server
    cd evals/real_tasks
    # 1. the runs (dev to choose; multi-step dev about 12 min, bench dev about 1 h on 4 CPU threads)
    python3 run_plan.py --model /path/to/model.gguf --tag mymodel --set cases_multistep.jsonl --no-think
    python3 run_plan.py --model /path/to/model.gguf --tag mymodel --set cases_dev.jsonl --no-think
    # 2. the rules' verdicts the combined way needs (Linux Swift 6.2 at /opt/swift, or set SWIFT=)
    ./run_swift.sh cases_dev.jsonl,cases_heldout.jsonl && python3 run_python.py cases_dev.jsonl cases_heldout.jsonl
    cp plan_runs/swift_multistep.json plan_runs/swift_multistep_heldout.json out/
    # 3. the scores, the chosen way (rules first, the model's plan when it does more)
    python3 plan_score.py out/plan_mymodel_cases_multistep.json --set multistep --way multi_model
    python3 plan_score.py out/plan_mymodel_cases_dev.json --set dev --way multi_model

`--no-think` turns a thinking model's thinking off (Qwen3's `enable_thinking`); other templates ignore it. The bars to
beat are the chosen row's below: bench dev 289/309 with talk 0/102; multi-step dev 39/60 with talk 4/20. The held-out
sets (`cases_heldout.jsonl`, `cases_multistep_heldout.jsonl`) are spent for Qwen3-4B; score a new candidate on them
once, after its setup is frozen on dev. A model shared with her chat mind would be the same file with no extra
memory; step 2 keeps the hands brain behind one interface, so the swap is one line of configuration.

## What was compared

| candidate | licence | file | how it runs here |
|---|---|---|---|
| the rules (today's `Hands` route, round 17 tree) | ours | - | RealTaskBenchTests (`run_swift.sh`) |
| Granite 4.0 1B, tool-mind's frozen shortlist router (D-66002) | Apache-2.0 | 0.99 GB in RAM | `run_router.py`, threshold 0.8 / request 0.5, as tool-mind froze it |
| **Qwen3-4B Q4_K_M** (no-think) | Apache-2.0 | 2.50 GB | `run_plan.py`: a planner of up to 4 calls, JSON-grammar gated |
| gemma-3-4b-it Q4_K_M (her phone mind already) | Gemma Terms of Use (free) | 2.41 GB | `run_plan.py`, same planner |
| Apple's on-device model (Foundation Models) | free, on-device | - | **not measured** (see below) |

The planner (`run_plan.py`, `plan_score.py`): per turn the crisis phrase screen runs first (`bridge/crisis.py`); then
one grammar-gated call writes a plan of up to 4 skill calls; then the request check asks "is this an order?" (P(yes),
v3 prompt, ≥ 0.5) on its own slot. The gate keeps a call only if every slot of the person's words appears in what they
said; then the guards: the deed gate's can't-do classes (buy, post) act on nothing; a home thing must be one they have;
an event must match their calendar; the model never asks its own follow-up. Her skills the bench did not have
(`calendar.change`, `home`, `place_remind`) are in the planner's grammar.

The way chosen, **multi_model**: the rules first; the model's plan replaces theirs only when it has two or more
skills, more than the rules found, and keeps everything the rules did. A one-skill turn stays the rules'.

## Dev (used to choose)

Real-task bench, dev (439 cases; requests 309, talk 102, can't-do 28):

| hands brain | right tool, Mac away | right tool, paired | right slots | talk taken | can't-do honest | wrong action on a can't-do |
|---|---|---|---|---|---|---|
| the rules | 283/309 (92%) | 280/309 (91%) | 246/264 (93%) | 0/102 | 28/28 | 0 |
| Qwen3-4B alone | 208/309 (67%) | 208/309 (67%) | 167/204 (82%) | 0/102 | 23/28 | 5 |
| Qwen3-4B, rules then model | 290/309 (94%) | 287/309 (93%) | 252/271 (93%) | 0/102 | 23/28 | 5 |
| **Qwen3-4B, multi_model** | **289/309 (94%)** | **290/309 (94%)** | **251/270 (93%)** | **0/102** | 23/28 | 5 |
| Qwen3-4B, multi_model, request v4 (not chosen) | 291/309 | 293/309 | - | 1/102 | 22/28 | 6 |

The 5 "wrong actions" on can't-do rows (e-053, e-054, e-056, x-031, x-043) are asks the bench wrote when she had no
such skill (a light, a lock, a calendar move): with `home` and `calendar.change` she can now do them. They stay counted
as wrong until step 2's registry decides what each skill may do (`home.control` is ask-first).

Request v4 was not chosen: it took one more talk line ("honestly my whole life runs on reminders at this point"),
and D-459 says no worse than the rules (0/102).

Multi-step set, dev (`cases_multistep.jsonl`: 60 made-up tasks, 20 talk lines that sound like them):

| hands brain | right skills | right arguments, given the skills | right order (strict tasks) | all right | talk taken |
|---|---|---|---|---|---|
| the rules | 10/60 (17%) | 10/10 (100%) | 0/14 (0%) | **10/60 (17%)** | 3/20 (15%) |
| Granite 1B shortlist, model | 8/60 (13%) | 5/8 (62%) | 1/14 (7%) | **5/60 (8%)** | 1/20 (5%) |
| Granite 1B shortlist, multi_model | 17/60 (28%) | 14/17 (82%) | 1/14 (7%) | **14/60 (23%)** | 4/20 (20%) |
| gemma-3-4b, model (request v4) | 37/60 (62%) | 26/37 (70%) | 11/14 (79%) | **26/60 (43%)** | 11/20 (55%) |
| gemma-3-4b, multi_model (request v4) | 38/60 (63%) | 28/38 (74%) | 11/14 (79%) | **28/60 (47%)** | 11/20 (55%) |
| Qwen3-4B, model | 46/60 (77%) | 42/46 (91%) | 9/14 (64%) | **42/60 (70%)** | 1/20 (5%) |
| **Qwen3-4B, multi_model** | 43/60 (72%) | 39/43 (91%) | 9/14 (64%) | **39/60 (65%)** | 4/20 (20%) |

The rules' 3 talk lines (m-talk-002, -013, -015) are Mac needs they send on; multi_model keeps them. The rules' other
"steps" on a multi-step ask are mostly half the ask.

Gemma was not run on the bench's dev set: it takes 11 of 20 talk lines on the multi-step set, so it cannot meet
D-459, and the run costs about 2 h. Granite 1B's shortlist cannot plan: it gives one call per turn.

**Chosen (frozen before held-out):** Qwen3-4B Q4_K_M, no-think, planner v1 + request check v3, threshold 0.0,
request 0.5, multi_model, with the guards.

## Held-out (sealed, scored once with the frozen setup)

Multi-step held-out (`cases_multistep_heldout.jsonl`, sha256 0470195…48b8f1 as in SEAL, written before any tuning:
40 tasks, 15 talk lines):

| hands brain | right skills | right arguments, given the skills | right order (strict tasks) | all right | talk taken |
|---|---|---|---|---|---|
| the rules | 6/40 (15%) | 6/6 (100%) | 0/8 (0%) | **5/40 (12%)** | 0/15 (0%) |
| Qwen3-4B, model | 21/40 (52%) | 16/21 (76%) | 4/8 (50%) | **16/40 (40%)** | 1/15 (7%) |
| **Qwen3-4B, multi_model (chosen)** | 20/40 (50%) | 17/20 (85%) | 3/8 (38%) | **16/40 (40%)** | 1/15 (7%) |

Held-out is well under dev (65% → 40%): dev's guards and prompt were fitted to words held-out does not use. What it
missed, read and not fixed: a second skill dropped (a heads-up or a text after a calendar move, the second of two
alarms or timers, the second half of "if not, add …"); health reads (steps, heart rate) and "how far is the nearest
library" got no plan; a thermostat with no thing named ("warm the house up to 72") is dropped by the home guard; an
unqualified "6:30" at 13:05 reads as 18:30; a conditional ("call Priya, and if she's busy remind me …") put out of
order. The one talk line taken: "my mom calls every sunday at 6 and asks about the weather" → alarm + weather.
The rules ask "where is work?" for a place reminder (the Swift test's world has no saved places): an honest ask, no
step.

Real-task bench held-out (289 cases, sealed, sha256 ea99f890…8248; it was already scored for the rules in round 17
and by tool-mind; nothing here was tuned on it). The rules on today's tree: right tool 125/202 (62%) Mac away,
127/202 (63%) paired; slots 100/118 (85%); talk taken 0/68; can't-do honest 16/19, 0 wrong; port differences 0 of
244. Granite 1B shortlist (tool-mind, frozen): 135/202 (66.8%), talk 1/68.

| hands brain | right tool, Mac away | right tool, paired | right slots | talk taken | can't-do honest | wrong action on a can't-do |
|---|---|---|---|---|---|---|
| the rules | 125/202 (62%) | 127/202 (63%) | 100/118 (85%) | 0/68 | 16/19 | 0 |
| Granite 1B shortlist (tool-mind) | 135/202 (66.8%) | 137/202 | 103/128 (80.5%) | 1/68 | 7/19 | 0 |
| Qwen3-4B alone | 142/202 (70%) | 142/202 (70%) | 102/136 (75%) | 0/68 | 10/19 | 7 |
| **Qwen3-4B, multi_model (chosen)** | **159/202 (79%)** | **161/202 (80%)** | **127/151 (84%)** | **0/68** | 14/19 | 3 |

The chosen setup is +17 points of right tool over the rules on words neither was tuned on, with no talk taken (D-459
holds on held-out). The 3 wrong actions are asks her new skills can do: "take the dentist thing off my calendar"
(calendar.change), "pls switch on the porch light" and "im locked out can u unlock the back door" (home). **Step 2
must make `home` unlock and lock ask-first, and a calendar cancel ask-first**, as the registry's permission. The
other 2 can't-do misses (a bank balance, tacos delivered) are the deed gate's reading, the same as before. The 6
"port differences" are turns whose action came from the model, which the Bridge's Python port does not run; the
rules alone have 0 of 244. Qwen held-out timing: median 7.03 s, p90 11.18 s a turn (Linux CPU, under memory
pressure).

## Speed and memory

- Linux CPU, 4 threads: median 5.94 s, p90 9.09 s a turn (dev). **Phone: not measured.**
- llama.cpp's own buffers at `-c 4096`: weights 2421.92 MiB (the 2.50 GB file, repacked), KV cache 576 MiB, compute
  86 MiB: about **3.0 GiB** while loaded. Granite 1B: 990.62 MiB + 320 MiB. With gemma (her mind, about 3.0 GB in
  memory per the QUICKSTART figure) also loaded, the two models need about 6 GB; whether the iPhone 17 Pro Max keeps
  both, or must swap them, is **not measured**. The server's peak RSS here (13.5 GB at `-c 8192 -np 2` with the grammar) is the server, not
  a phone figure.

## Apple's on-device model: not measured

GitHub's macOS VMs report `deviceNotEligible` for Foundation Models (F-phone-03). The probe
`tools/skills_bench/apple_plan.swift` (same system prompt and cases as the planner, greedy, 120 s bound) runs in
core-mac (`continue-on-error`); it prints `APPLE-PLAN not measured: <reason>` there. Compile 50743887673 (step 1, success): core-mac is macOS 15.8.3, so the probe printed "APPLE-PLAN not measured: this OS is older than macOS 26". **Ask for checkup (through the
lead):** a skills-bench line in checkup that runs `apple_plan` on a device with Apple Intelligence, writes
`plan_apple_cases_multistep.json`, and is scored with `plan_score.py --set multistep`.

## Reproduce

    export LLAMA_SERVER=<llama.cpp b13004>/build/bin/llama-server
    python3 evals/real_tasks/run_plan.py --model Qwen3-4B-Q4_K_M.gguf --tag qwen3-4b --set cases_multistep.jsonl --no-think
    python3 evals/real_tasks/plan_score.py out/plan_qwen3-4b_cases_multistep.json --set multistep --way multi_model
    python3 evals/real_tasks/plan_score.py out/plan_qwen3-4b_cases_dev.json --set dev --way multi_model
    python3 evals/real_tasks/plan_score.py --rules --set multistep

Qwen3-4B: `Qwen/Qwen3-4B-GGUF@bc640142c66e1fdd12af0bd68f40445458f3869b`. Granite: `ibm-granite/granite-4.0-1b-GGUF@638f3dd95f5183fadecdc7b57064b5f7eb6f8b87`.
gemma: `ggml-org/gemma-3-4b-it-GGUF@d0976223747697cb51e056d85c532013931fe52e`. The runs are in `plan_runs/`.

## Step 2: one skill registry (first part)

- `AmikaCore/SkillRegistry.swift`: every skill her hands brain may plan (30, the bench's tool names), each with a
  name, a plain description, an input schema, its permission (read / act / ask first / never from the Watch), the
  AGENT.md switch that gates it, whether it waits for the crisis model's verdict, and honest done / failed lines.
  `planSchema` builds the planner's grammar from it, over the switched-on skills only. Apple Home's permission
  depends on the call: a lock, an unlock or a door always asks first and is never done from the Watch, which is
  where held-out's 3 wrong acts were.
- `AmikaCore/SkillPlan.swift`: a plan runs one step at a time. Before each step: the phrase screen has read the
  turn (it runs inside, whatever the caller read); its switch; the Watch; its input schema; on a flagged turn no
  act runs; a deed that cannot be undone, or sends their words off the phone, waits for the model's verdict
  (`LateFlag.verdictClears`); ask first stops at her read-back until their yes. After it runs, its result is
  checked before the next step; a failure or a failed check stops the plan and she says what was not done.
- `AmikaCore/HandsPlanner.swift`: the hands brain behind one interface (`HandsPlanner`), and `PlanChoice`, the
  same "the model only adds to the rules" rule the bench scored.
- Settings > Skills (`SkillsScreen`): every phone skill with its switch, what it does, its permission, and the
  skills that share its AGENT.md switch. Turning one on never skips the read-back of a tool off by default.
- Tests: 17 in `SkillRegistryTests.swift` (Linux); `test_plan.py` checks every skill the planner can call is in the
  registry with the same required inputs.
- **"What I did" (part 2):** `DidLog.swift`. Every act of the phone's hands is filed: one entry per part of the
  ask, under its registry skill, with its result (done, failed, asked, refused), where it came from (iPhone, Watch,
  Siri) and, for a booking, its short name. Settings > What I did shows 30 days, newest first. It is a private file
  out of backups; Delete All removes it. Nothing of a flagged turn is filed: a flagged turn never reaches it, a late
  flag removes what its turn filed, and a step the crisis rules held files nothing. A detail that looks like a secret
  is dropped. `recap(day)` is the evening recap's line for step 5. Steps 3 to 5 write to the same log.
  Tests: 9 in `DidLogTests.swift` (Linux). Not measured: the screen on a phone (the Compile builds it).
- **What asks first (inject-redteam):** a model's plan is always read back whole, reads included, and nothing of it
  runs before a yes to exactly that plan. In the rules' plan only a pure read runs without a question: what changes
  something, or sends their words off the phone (Maps, Wikipedia, their Mac), asks whatever its switch says. A yes is a
  digest of the skill and its arguments (`SkillApproval`), used once, never a step's number. None of this is in the
  app yet (no plan runs there); the rules' own turns go as before, and Settings shows how those go.
  To settle when it is wired: a yes to "which: 1" names a number, so the app must resolve it to the reminder she read
  out before she asks. Tests: `SkillAskTests`.
- **Not done yet:** no model planner is loaded on the phone, so the rules' plan is the only one, and the rules'
  turn still runs every part of a two-part ask even when one fails (round 30b); `SkillPlan` (stop at the first part
  that fails) runs only a model's plan. It takes over when a planner is loaded behind `HandsPlanner`.

## What works with only the iPhone, and what needs the Mac

Every skill in the registry runs on the iPhone alone except one, `mac` (`Skill.needsMac`, tested).

| On the iPhone, no Mac | Say it like |
| --- | --- |
| Reminders, alarms, timers: set, list, move, cancel | "push my alarm back to 7:30" |
| Reminder at a place | "remind me to buy stamps when I leave work" |
| Calendar: read, add | "am I free Thursday evening", "put the vet on my calendar for Friday at 4" |
| Calendar: move or cancel an event (new) | "move my dentist to 4", "cancel lunch with Sam on Friday" |
| Lists: add, take off, read, clear | "add oat milk to the shopping list" |
| Weather, places and travel time, facts (these use the internet) | "do I need an umbrella tomorrow" |
| Music | "skip this song" |
| Message or call: she opens it, you send or dial | "text Priya that I'm running late" |
| A contact's number (new) | "what's Sam's number" |
| Shortcuts, Health reads, Apple Home | "run my morning shortcut", "how did I sleep last night" |
| What she did for you today (new) | "what have you done for me today" |

Needs the Mac: reading and sending mail, web and app tasks, looking at the Mac's screen or camera. The Mac's command
line (step 4) and servers a person adds (step 3) are not built yet.

**Moving or cancelling an event** is read back with its name, day and time, and done only on a whole yes on the very next
turn. She changes one event, never a series, and only if it is still exactly as she read it. She leaves alone an event
with other people on it (changing it would write to them) and a calendar she can't edit. A time she can't read ("the
14th", "next week") changes nothing. In a care episode she leaves the calendar as it is.

40 made-up asks: 29 right before this pass, 39 on the first scored run, 40 after one fix (`evals/phone_alone`). Not
measured: a real calendar, address book or voice.
