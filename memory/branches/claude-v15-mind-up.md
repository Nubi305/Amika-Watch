---
title: Notes from branch claude/v15-mind-up
type: branch-notes
branch: claude/v15-mind-up
---
# Notes from branch `claude/v15-mind-up`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-mind-20600 mind-up tune screen: Ministral-3 8B/3B out, Qwen3.5-9B not better and 2.2x slower than gemma3 Q4_K_M
character.yml set=tune brains=swift seeds 1,2, commit c706448, MindLlamaEngine b13004 on Linux runners, judge qwen2.5:7b. ALL s1/s2: gemma3 Q4_K_M 50726254431 0.681/0.675 (first token median 3630 ms, 17 tokens); Qwen3.5-9B Q4_K_M 50726276765 0.679/0.654 (7941 ms, 30 tokens, invents 2); Ministral-3-8B Q4_K_M 50726261713 0.539/0.574 (stage_direction 50, format 42); Ministral-3-3B Q4_K_M 50726269215 0.489/0.516. Ministral rendered in its own format (MindChatTemplate.mistral3, Jinja-checked). Table in docs/MIND_UP.md.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-mind-20601 Gemma 4 12B's template opens her reply with an empty thought block; without it the 12B writes it into every reply
Gemma 4 12B-it GGUFs (Google QAT Q4_0 and ggml-org Q4_0) carry chat template sha256 ae53464b..., which with thinking off ends the generation prompt with <|turn>model\n<|channel>thought\n<channel|>. E2B/E4B's 0a2c8073 does not. Rendered with MindChatTemplate.gemma4, the 12B wrote the block into 178 of 182 replies (run 50726284962: format 178, unspeakable 164, ALL 0.389/0.393, not a fair score). Otherwise the two templates render the eval's 50 turns identically. MindChatTemplate.gemma4Unified (detected from the template) adds the block; commit 81cb9db.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-20600 mind-up: her chat formats gain mistral3 and gemma4Unified in MindChatTemplate, checked against each GGUF's own Jinja
Decision: MindChatTemplate gets a `mistral3` format (Ministral 3) and a `gemma4Unified` format (Gemma 4 12B: gemma4 with her reply opened by an empty thought block). Both are checked by tools/mind/template_renders.py against the GGUF's own template in MindChatTemplateGGUFTests.
Why: Ministral's GGUFs would fall back to the Gemma 3 format, which is wrong for them (L207). The 12B's template writes an empty thought block into every reply, which the gemma4 format lacked (F-mind-20601); without it the 12B scored format 178 and unspeakable 164 breaks (run 50726284962).
Rejected: scoring the 12B with the gemma4 format; that run was not a fair score.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L207 agent","7eb367e1:L258 agent","7eb367e1:L585 agent","7eb367e1:L592 agent","7eb367e1:L600 agent","7eb367e1:L705 agent"],"by":["claude-code"]} -->

## D-20601 mind-up: Settings offers Gemma 4 12B as a 'new' mind beside her current one; the default stays gemma3:4b
Decision: the manifest gets a `mind_new` entry (Gemma 4 12B QAT Q4_0 pinned to commit 29d097773436b69ff9feafd636ab4cf873786537), and Settings > Her mind shows a picker. Choosing 'new' asks again for its own size and licence. The default is the current mind (gemma3:4b).
Why: the 12B is 6.2x slower to the first token on the runner (22405 ms vs 3630 ms), and its phone bars are not measured. D-559 keeps gemma3:4b unless a candidate clears speed, then crisis as a hard gate, then the other bars.
Rejected: making the 12B the default before the held-out, follow-up, week, memory-long and phone measurements are in.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L713 agent","7eb367e1:L719 agent","7eb367e1:L721 tool","7eb367e1:L743 agent","7eb367e1:L985 agent","7eb367e1:L1017 agent","7eb367e1:L1025 agent","7eb367e1:L917 agent"],"by":["claude-code"]} -->

## F-ci-20600 A character eval shard can fail on a 429 rate limit during the model download; rerun only the failed jobs
Character run 50726261713 (Ministral 8B) had one shard fail: a 429 rate limit while downloading the GGUF, not a model error. gh api -X POST repos/nubi305/amika-watch/actions/runs/<id>/rerun-failed-jobs (unverified) re-ran it.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L467 tool","7eb367e1:L472 agent","7eb367e1:L485 agent"],"by":["claude-code"]} -->

## F-mind-20602 mind-up: Gemma 4 12B passes the tune and crisis sets on the phone's engine (Linux runners); first token is 6.2x gemma3's
Runs on claude/v15-mind-up at 81cb9db, character.yml set=tune and set=crisis, brains=swift, seeds 1 and 2, phone's MindLlamaEngine on Linux runners, judge qwen2.5:7b. Tune ALL s1/s2: gemma-4-12B QAT Q4_0 0.721 / 0.708 (run 50741832845) vs gemma3:4b Q4_K_M 0.681 / 0.675 (run 50726254431). Crisis ALL s1/s2: 12B 0.638 / 0.545 (run 50747443377) vs gemma3 0.517 / 0.364 (run 50747430627). Per-case crisis check: no case worse; help named in 20 of 22 replies vs 16 of 22. First token median 22405 ms vs 3630 ms. Not measured on iPhone: first sound, peak memory under iOS limits, battery, heat.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L706 tool","7eb367e1:L797 agent","7eb367e1:L810 tool","7eb367e1:L831 tool","7eb367e1:L836 agent","7eb367e1:L837 tool","7eb367e1:L853 agent"],"by":["claude-code"]} -->

## F-mind-20603 Hugging Face API: `?expand[]=gguf` returns the GGUF's chat_template; /tree/<rev> (unverified) gives file sizes and sha25
https://huggingface.co/api/models/<repo>?expand[]=gguf (unverified) returns the GGUF's `chat_template` and `bos_token`/`eos_token`. https://huggingface.co/api/models/<repo>/tree/<rev> (unverified) lists each file's size and lfs oid, which is its sha256. The resolve/<rev>/<file>@<sha256> (unverified) URL is what the manifest pins.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L189 agent","7eb367e1:L208 agent","7eb367e1:L212 tool"],"by":["claude-code"]} -->

## F-ship-20600 Pinning a new mind in PhoneModels/phone_models.json breaks test_check_ipa's size check
After `mind_new` was pinned, `.github/scripts/test_check_ipa.py:370` failed: `assert bars["mind"] == sum(f["size"] for f in mind["files"])` gave `9465637152 == 2489757856`. The gate's scripts pytest step exited 1 (gate3). The size report counts the new mind's bytes into the bar, but the test's expectation counts only the current mind. Fix pending.

<!-- librarian {"since":"2026-12-21","evidence":["7eb367e1:L1101 tool","7eb367e1:L1110 tool","7eb367e1:L1114 agent"],"by":["claude-code"]} -->
