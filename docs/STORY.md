# Our Story — the nightly journal

Steal list #22 (daily summary) and #41 (summaries), creative extension; docs/V15_DESIGN.md section 6 (the built-in
daily summary at 21:00), spec 18.2 (memory) and 20.2 (data lifecycle).

Each night Amika writes a few lines about the user's day with her: what they talked about, the ideas they saved,
how often she looked, their workouts, and how many messages still need a reply. Optionally the user's own ComfyUI
paints a small postcard of the day. Everything stays on the PC; the iPhone shows it under Home > **Our Story**.

## How an entry is made (bridge/journal.py)

`run_nightly(ctx, now)` writes the page for the local day. Before 04:00 it is the day that just ended (a late or
caught-up run). A page covers its day **up to the time it is written**: a later run (21:05 after an early "Write
today's page", or a run after midnight) re-collects from the page's start to now and rewrites it; a run at or before
its `covered_to` changes nothing. A new page starts where the previous one stopped when that is within 48 hours, else
at local midnight in the Bridge's time zone (23 or 25 hours on DST days), so every hour lands on exactly one page.
Runs go one at a time (one lock for the scheduler and `POST /journal/run`). If Delete All runs while a page is being
written, the run saves nothing and queues no postcard (a wipe generation, as in bridge/messages.py).

1. **Facts.** Collected from what the Bridge already holds, each with an id (`F1`...):
   - talks: `chat_history` (how many times, in how many conversations, and up to 6 of the user's own lines);
   - Quick Ideas: `ideas` (count and up to 5 texts);
   - Looks and workouts: counted by the journal as they happen (`journal_day_events`): `POST /look` answered 200,
     and `POST /health-context` with an active workout, only while Health Context is on (D-12). Turning it off
     deletes the recorded workouts. These rows are kept 2 days;
   - the digest: **counts only** (needs a reply / waiting). A sender or subject never enters an entry: the Bridge
     keeps mail at most 24 h (spec 20.2) and the journal keeps a year.
2. **Writer.** The local Ollama model (`OLLAMA_BASE_URL`, `OLLAMA_MODEL`; refused if not this PC or the home network,
   or a `-cloud` model, D-01/R-001) gets the facts, the user's words marked UNTRUSTED (bridge/sanitize.py), and must
   answer JSON sentences that each cite fact ids.
3. **Check** (`grounded` in bridge/journal.py). The check reads the sentence after Unicode NFKC and casefolding,
   so fullwidth letters, ligatures and words in any script are read like any other word, and the text that is
   stored is the text that was checked. A sentence is kept only if all of this holds; otherwise it is dropped:
   - it cites known facts, holds no link, and is at most 240 characters;
   - **one fact per clause**: the sentence is split at "and", "but", "or" and punctuation, and each clause must
     come from one of the cited facts. Every word in the clause that is not a free word must be in that fact, as
     the same word or its regular singular / plural ("idea" / "ideas"; not verb forms: "reply" does not allow
     "replied"). Every number, as digits or a word ("twice", "five"; "no" and "none" count as 0), must be in that
     fact with the same thing after it: "3 times in 1 conversation" does not allow "1 time in 3 conversations";
   - **free words** are only: a, an, the, and, or, but, also, too, to, of, in, at, with, on, this, that, these,
     those, it, its, you, your, yours, yourself, today; the forms of "be" (not in a sentence that quotes the
     user); and she / her / hers when the cited fact names Amika. Not free, so they must be in the fact:
     negations ("not", "never"), action and reporting verbs ("went", "got", "made", "kept", "saved", "asked",
     "said"), do / have, time words ("tonight", "before", "after", "yesterday"), quantity words ("all", "both",
     "most", "over", "about", "several") and every name, including Amika's;
   - **the user's own words** (a "You said" or "Idea" fact) can be used in one way only: the whole quote, word for
     word, inside quotation marks, right after "you said" / "you mentioned" / "you told Amika" (a talk line) or
     "idea" / "you saved the idea" (an idea), or joined by "and" to a quote of the same kind before it. After the
     closing mark only the end of the sentence or a new clause starting with "you" may follow. A retelling,
     however close, is dropped;
   - any character that is not a letter, digit, space or plain punctuation (an emoji, a symbol, a combining mark)
     must be in the cited fact.

   The title is always the date: the model's title is not used. If nothing survives, or Ollama is down, the entry
   is the plain list of facts (`written_by: "plain"`), and the app says so. A day with no facts is "A quiet day"
   and the model is not asked.

   **What this stops** (each is a test in tests/test_journal.py):
   - a person, place, thing, feeling, time or number the cited fact does not hold ("You flew to Paris", "at the
     hospital", "tonight", "five times", "several times"), in any script ("in Москва", a whole Russian or Japanese
     sentence, fullwidth "Ｂｅｒｌｉｎ", an emoji);
   - a negation of a fact ("You did not talk with Amika today", "You saved no ideas");
   - an action built on the user's words: a wish told as done ("I want to go to Paris someday" does not give "You
     went to Paris"), "You got a dog" from the idea "look at dog adoption", "You quit your job" from "I am not
     going to quit my job", "You won the lottery" from a line that orders it. The page can only say `You said
     "..."` with the line whole;
   - the user's words given to someone else, denied, counted or continued (`Amika said "..."`, `You never said
     "..."`, `You said "..." 3 times`, `You said "..." and you did`);
   - a number moved to another thing, and two facts mixed into a third claim ("You saved 2 ideas in 1
     conversation");
   - look-alike word forms ("cars" does not allow "caring").

   **What it does not stop**:
   - a clause that puts one count fact's own words in another order: "Amika asked you to look 1 time" from "You
     asked Amika to look 1 time", "You needed a reply" from the digest fact (the first is a test);
   - a true quote that misleads on its own: the page shows what the user said, also when it was a joke, a wish or
     an order to Amika. It is shown in quotation marks as said, never as an event;
   - "today" for a line that was said the evening before (see "A page's date" below);
   - a wrong fact: the check compares a sentence with the facts, not the facts with the world.

   The price: many true sentences are dropped too ("You went running", "You chatted with Amika"), so a real
   model's page may often be the plain list. How often is not measured.

   **A page's date.** A new page starts where the last one stopped (within 48 h). If the PC was off at 21:05, the
   evening before is on the next day's page under the next day's date. A later run rewrites the page from the
   chat history and ideas as they are then: lines the 500-line cap has dropped since, or that the user deleted,
   leave the page.

It never sends anything proactive and keeps no counter: delivery belongs to the alerts piece's scheduler.

## Scheduling

No timer of its own. When the alerts piece's scheduler is in `ctx.state["scheduler"]`, the journal registers
`register_builtin(BuiltinTask(id="builtin-story-journal", title="Journal", cron="5 21 * * *", deliver="digest", run=journal_task))`, where `journal_task(now)` runs `run_nightly` and returns None (no alert, the proactive cap untouched). Agreed with the alerts session (V15_DESIGN 6a); its own `builtin-daily-summary` at 21:00 is her spoken sum-up, so the journal runs at 21:05.
The scheduler is merged (bridge/scheduler.py): `GET /scheduled-tasks` lists `builtin-story-journal`, and Delete All
keeps it. `POST /journal/run` writes or
extends today's page on demand (the empty state's "Write today's page"): it answers `202 {started, date}` at once and
runs in the background, and the iPhone lists `/journal` every 5 seconds for up to a minute until that page is new.

## API

| Method | Path | |
|---|---|---|
| GET | `/journal?days=7` (1..3650) | `{entries: [JournalEntry]}` newest first |
| POST | `/journal/run` | `202 {started, date}`; `started: false` when a run is already going |
| GET / POST | `/journal/settings` | `{retention_days}` 30..3650, default 365 |
| GET | `/journal/{YYYY-MM-DD}/postcard` | `image/png`, 404 when none |

`JournalEntry = {date, title, text, sentences: [{text, facts}], facts: [{id, kind, text}], counts: {talks, ideas,
looks, workouts, needs_reply, waiting}, written_by: "ollama"|"plain", covered_from, covered_to, created_at,
postcard: "none"|"queued"|"ready"|"failed"}`. Fixtures: `AmikaCore/Tests/AmikaCoreTests/Fixtures/bridge/journal_*.json`,
decoded by AmikaCore `Journal.swift`.

## Privacy and retention

- Entry content is never logged: the log gets `event: journal`, a status, the writer (`mode`), the fact count and
  an error kind.
- Entries live in `bridge.db` and are purged by the daily 03:00 job after `retention_days` (default 365). Delete All
  removes entries, postcards, day events and the setting.
- Entries hold the user's own words, verbatim: up to 6 talk lines and 5 ideas per day, and the day's workout types
  (only while Health Context is on), for as long as the retention setting, though chat history keeps only its newest
  500 lines and ideas 30 days. PRIVACY.md says so. The iPhone sets the retention in Our Story > **Keep pages** (1
  month, 3 months, 1 year, 2 years, 10 years).

## Postcards (bridge/postcard.py, optional)

Off unless `COMFYUI_URL` is set, and refused unless it is this PC or the home network. When an entry is written, one
image is queued from a workflow:

- `art/private/postcard_workflow.json` if it exists (git-ignored, D-009): the user's own workflow, which may use the
  art pipeline's private reference to show Amika. It never enters the repository;
- else the committed `bridge/postcard_workflow.json`: a plain SDXL text-to-image scene with **no person** (people
  and faces in its negative prompt), checkpoint `COMFYUI_CHECKPOINT` (default `animagine-xl-4.0.safetensors`, the
  art pipeline's base model).

The prompt is fixed words per kind of fact ("two cups of tea", "an open notebook", "running shoes by the door"...);
the user's sentences never go into it. Placeholders: `{{PROMPT}}`, `{{NEGATIVE}}`, `{{SEED}}` (from the date),
`{{CHECKPOINT}}`. It is queued only on the nightly run or later (21:00 to 04:00) and when the page has none yet or
the last one failed, so an early page and its extensions are painted once. There is no background task: the image
is fetched when the iPhone lists the journal (2 s timeout, and the first network failure ends that round, so a
sleeping ComfyUI does not hold the list) or asks for the postcard. A postcard still queued 6 hours after it was
submitted is marked failed. The PNG is stored with the entry with its text chunks removed (ComfyUI writes the
workflow and prompt into them), served only to the authed iPhone, shown in memory, never saved to Photos.

ComfyUI keeps its own copy in its output folder and the job in its history. Delete All asks ComfyUI to forget the
jobs this Bridge queued (`POST /history {delete}`, best effort; `journal_postcard_jobs` holds the ids) and, when
`COMFYUI_OUTPUT_DIR` is set, deletes `amika_postcard_*` there; a file it cannot delete makes Delete All answer
`store_wipe_failed`. Without `COMFYUI_OUTPUT_DIR` it cannot reach the files: the log says `output_not_deleted` and
PRIVACY.md tells the user to delete them by hand. A Delete All while a postcard is being queued takes the job back
out of ComfyUI's queue and history.

## iPhone

Home > **Our Story** (`journalButton`) opens the journal: date, title, the postcard if any, the sentences, the counts
line, and who wrote it. Below the pages, **Keep pages** opens the retention picker. It is a Home button and a sheet, not a sixth tab: on iPhone a sixth tab moves Settings into
"More", which the five-tab UI and accessibility tests rely on. `-AmikaUITest` shows `JournalEntry.sample`;
`JournalUITests` checks it in light and dark (screenshots), runs the accessibility audit on the journal and on the
Keep pages picker with the shared rules (AuditRules.swift, D-46), and checks that picking 3 months marks it.

## Not measured

- A real Ollama model's sentences: how many survive the check (it is strict: a model that does not copy quotes
  whole, or uses verbs the facts do not hold, falls back to the plain list), and how they read. Tested only with
  fakes.
- The journal sheet's accessibility audit after the Keep pages row was added: at 3144dae the test failed at app
  launch in CI (run 46925114448), so the audit did not run; the picker's audit passed. The Home button "Our
  Story" had a contrast issue ignored as "under the tab bar" in that run; not checked scrolled clear of the bar.
- Whether the nightly run's wait for Ollama (up to 120 s) delays other built-in tasks due at the same minute.
- ComfyUI's `POST /queue` and `POST /history` delete calls, and deleting files in a real output folder on Windows
  (a file ComfyUI holds open). Tested with fakes and a temp folder.
- A real ComfyUI: the committed workflow's node names follow ComfyUI's API format but were not run; render time and
  VRAM are not measured.
- The scheduler: tested through the real bridge/scheduler.py in the Bridge tests (registration, Delete All keeps
  the task); not run against a clock on a real PC.
- Known and not fixed: `journal_postcard_jobs` rows (job ids and dates) stay until Delete All, because they are
  what lets Delete All clear ComfyUI's history; Delete All's call to ComfyUI is synchronous (up to 2 s when
  ComfyUI's PC is asleep); workout types stay in pages already written after Health Context is turned off.
