# Companion ideas from open-source projects (research, 2026-12-16)

A research pass for the person's ask: "improve her as much as you can... look at other repos". Read from each
project's own repository and docs; nothing measured on an iPhone. Ideas only: we rebuild, we do not copy code (R-017).
Blocked from the cloud session: docs.openclaw.ai, hermesagent.com, docs.letta.com (the same docs were read in the repos).

| # | Idea | Source (licence) | Why it helps her | Fit (free, local, iPhone-first) | Effort | Goes to |
|---|---|---|---|---|---|---|
| 1 | Gated, visible, lockable self-edits of SOUL.md and memory; injection and invisible-Unicode scan on every write | NousResearch/hermes-agent (MIT); openclaw/openclaw (MIT) | The person sees how she changed; pinned traits cannot drift | Yes | S | soul |
| 2 | Background reflection over past conversations: corrections, then preferences, then new facts, then contradictions; nothing from untrusted text | letta-ai/letta-code (Apache-2.0); OpenClaw memory docs | Corrections stick without being asked | Yes (on charge; Mac when present) | M | memory |
| 3 | End-of-turn detection from audio (Smart Turn v3, 8 MB ONNX) and streaming speech-to-text on the Neural Engine (FluidAudio) | pipecat-ai/smart-turn (BSD-2); FluidInference/FluidAudio (Apache-2.0) | Waits through pauses, answers sooner when the person is done | FluidAudio on iOS: yes; Smart Turn on iOS: not verified | M | talk-flow |
| 4 | Bounded core memory with a fill gauge; duplicates refused; no whole-entry replace | Hermes Agent | A small, stable prompt for a 4B model | Yes | S | memory |
| 5 | Facts with validity windows (true now / true then) | getzep/graphiti (Apache-2.0), idea only | Stops treating an old job as current | Yes, as columns in our store | M | memory |
| 6 | Profile plus event timeline, extracted in batches | memodb-io/memobase (Apache-2.0) | "When did I last...?"; less battery than per-message | Yes (its latency claims disagree) | M | memory |
| 7 | Lore entries with sticky / cooldown / delay rules | character-card-spec-v3 (MIT); SillyTavern docs | Backstory and inside jokes come up when relevant, not on repeat | Yes | M | character |
| 8 | Proactive checks that return NO_REPLY unless there is something to say; active hours; owner only | OpenClaw heartbeat docs | Reaches out without spamming | Yes (iOS budgets not measured) | S-M | speaks-first |
| 9 | Interrupting her on the speaker without headphones (echo cancellation) | Open-LLM-VTuber (MIT); FluidAudio | Real conversation on the speaker | Not measured on device | M | talk-flow |
| 10 | Short tool cards in the prompt; a tool's full rules only when it is picked | Hermes skills (agentskills.io standard, not fetched) | Fewer wrong tool calls on a small model | Yes | S-M | errands |

## Avoid

1. AGPL code (SillyTavern, Honcho): ideas only.
2. Memory servers that default to cloud embeddings or an OpenAI key (OpenClaw memory search, Honcho): breaks R-001.
3. Importing community character cards as they are: a V2 card's system_prompt and post_history_instructions override
   the user's prompt by default. Only description and examples, through the gated SOUL flow, if ever.
