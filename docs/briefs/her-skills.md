# her-skills: a smart, proactive assistant with skills, MCP servers and the Mac's command line

Branch `claude/v15-her-skills`, from the lead (51d2b2879). Opus builds; a Fable reviewer and the crisis audit read
before the merge (R-013, R-022). Push with `[skip ci]`; one Compile (workflow 441901642) per step, when at most one
Compile run is in progress. It ships in the first build that passes the product bar (R-27801); build it now.

## Why (R-27803, R-27802, the person's words)

"She has to be a proactive companion, a proactive assistant. She needs to be very smart. Maybe she needs to have
available skills, MCPs to cli capabilities." And: "I shouldn't have to be involved in every step. I'm telling her what
to do. She needs to be active, proactive."

## What exists (read before building; reuse, don't duplicate)

phone-hands (reminders, timers, alarms, calendar), errands, hands-more (Shortcuts, Health, Contacts), smart-home, ways-in
(App Intents, Siri), place-remind, remind-me (the proactive gate), the Mac's hands and web eyes through the Bridge
(mail, messages, apps, search), and tool-mind (`claude/v15-tool-mind`: a free model router on the real-task bench
`evals/real_tasks/`; it missed its bar and ships off, D-27804). her-messages (`claude/v15-her-messages`) is building
auto-replies now; its skills join the registry when it lands.

## What to build (one step each)

1. **Her hands brain, chosen by numbers.** Free models only (R-001). Add Apple's on-device model (the Foundation Models
   framework: tool calling and guided generation) as a candidate next to tool-mind's best and a strong Apache-2.0 tool
   caller that fits the iPhone 17 Pro Max (e.g. Qwen3-4B at Q4; measure memory). Score on the real-task bench (dev to
   choose, sealed held-out once) plus a new multi-step set of 60 made-up tasks ("move my 3 pm to tomorrow and tell
   Sam", "check the weather for my run and remind me at 6"): right skills, right arguments, right order, and never
   ordinary talk taken as an order (no worse than the rules, D-459). Apple's model can't run on Linux: try the
   core-mac runner; if Apple Intelligence isn't there, add a skills-bench section to the person's checkup
   (`claude/v15-checkup`, coordinate through the lead) and say "not measured" until it runs on their phone.
2. **One skill registry.** Every skill she has, in one place: name, plain description, input schema, permission
   (read / act / ask first / never from the Watch), and an honest result line. Her hands brain plans; each step runs,
   then is checked before the next. The crisis screen runs first on every turn, and an act on a flagged turn waits
   (D-27801, D-27802 `LateFlag`). Settings > Skills lists them, each with a switch.
3. **MCP servers.** An MCP client in AmikaCore (Swift; JSON-RPC over streamable HTTP, per the current specification
   from github.com/modelcontextprotocol). The person adds a server by URL; bearer or OAuth sign-in; secrets in the
   Keychain, never in logs, notes, tests or CI. Each server's tools become skills: read-only by default, and the person
   allows acting per tool. Every call goes into her "What I did" log. Tests run against a made-up local MCP server.
4. **The Mac's command line (optional, R-021).** A "Mac command" skill through the Bridge. It runs commands from an
   allowlist the person edits, ask first by default, with timeouts, truncated output, never sudo, and file changes only
   inside a folder the person chooses. Every run is logged. With the Mac away, she says so plainly.
5. **Proactive engine.**
   - Triggers: time, place, a message from a chosen person (her-messages), calendar changes, a reminder due,
     weather, a long quiet.
   - She decides whether something is worth doing or saying. She acts with her skills within the person's limits, or
     brings it to them within D-27809's budget, a setting with default 4 a day.
   - An evening recap of what she did.
   - Nothing proactive during a care episode or the check-in window (R-2200).

## Rules that bind this task

R-27803, R-27802, R-27801 (no new crash paths: no `!`, `try!` or `fatalError` here; every escaping closure is
`@Sendable`, F-crash-27800). R-001 free models only, R-002, R-003, R-004, R-022 crisis first with no regression, R-2200,
D-27801/D-27802, D-009 privacy (nothing of the person's leaves the phone except to their own Mac, or to an MCP server
they added, and only what that tool call needs), R-017 ideas not code, R-024, R-97200, R-2201 they/them, R-28900 commit
subjects. Push only to `claude/v15-her-skills`.
