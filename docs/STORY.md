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
3. **Check.** A sentence is kept only if it cites known facts; every content word in it (everything but a short
   list of function words and neutral reporting verbs such as "said", "told", "saved", "went") appears, after a
   crude stem, in the facts it cites; every number, as digits or a word ("twice", "five"), appears in them; it holds
   no link and is under 240 characters. The title is always the date: the model's title is not used. If nothing
   survives, or Ollama is down, the entry is the plain list of facts (`written_by: "plain"`), and the app says so. A
   day with no facts is "A quiet day" and the model is not asked.

   What this stops: a sentence that names a person, place, thing, time, number or feeling that its facts do not
   hold ("You flew to Paris and met your sister at the hospital", "five times", "several times", "every Sunday").
   What it does not stop: a sentence built only from its facts' own words that still says something wrong ("Zelda
   said your sister bakes plum cake" from "my sister Zelda bakes plum cake"), or a misleading order of true facts.
   Both cases are tests in tests/test_journal.py.

It never sends anything proactive and keeps no counter: delivery belongs to the alerts piece's scheduler.

## Scheduling

No timer of its own. When the alerts piece's scheduler is in `ctx.state["scheduler"]`, the journal registers
`register_builtin(BuiltinTask(id="builtin-story-journal", title="Journal", cron="5 21 * * *", deliver="digest", run=journal_task))`, where `journal_task(now)` runs `run_nightly` and returns None (no alert, the proactive cap untouched). Agreed with the alerts session (V15_DESIGN 6a); its own `builtin-daily-summary` at 21:00 is her spoken sum-up, so the journal runs at 21:05
(until the alerts branch is merged this runs only in tests). `POST /journal/run` writes or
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
Keep pages picker, and checks that picking 3 months marks it.

## Not measured

- A real Ollama model's sentences: how many survive the stricter check (a model that paraphrases freely may often
  fall back to the plain list), and how they read. Tested only with fakes.
- ComfyUI's `POST /queue` and `POST /history` delete calls, and deleting files in a real output folder on Windows
  (a file ComfyUI holds open). Tested with fakes and a temp folder.
- A real ComfyUI: the committed workflow's node names follow ComfyUI's API format but were not run; render time and
  VRAM are not measured.
- The scheduler call: agreed with the alerts session and tested against a fake of its API only, until the alerts branch merges.
