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
   stored is the text that was checked. It does not judge whether a sentence is true. It allows only two kinds of
   parts, and drops a sentence that holds anything else:
   - **a count fact, restated.** The fact's own words, in the fact's own order, starting at its first word.
     Allowed differences: singular / plural ("time" / "times"), a number as a word ("three", "twice"; "no" only
     where the fact says 0), "her" where the fact says Amika, and these added words anywhere: a, an, the, today,
     also, too, your. A fact may be stopped where it starts a new count with "and" ("At the end of the day, 2
     messages still needed a reply" without "and 1 was waiting on someone else"), and "You talked with Amika 3
     times" may leave off "in 1 conversation". Nothing else may be left out, moved or added. Several restated
     facts need "and", "but" or punctuation between them; after a "you" clause the next one may drop its "you"
     ("You saved 2 ideas and talked with Amika 3 times").
   - **the user's own words** (a "You said" or "Idea" fact): the whole line, inside a matching pair of quotation
     marks (double ones when the line holds an apostrophe). The words are the user's, compared after NFKC and
     casefolding, so capitals may differ; a "." or "," may sit just inside the closing mark, nothing else (no "?"
     or "!", which would change what was said). The quote must come right after its introduction:
     - a talk line: "you said" / "you mentioned" / "you told Amika";
     - an idea: "you saved the idea", "idea:" or "the idea", or listed after "... ideas:";
     - "saved the idea" without "you" only after a restated fact that starts with "you", or after another quote,
       and a separator ("You asked Amika to look 2 times and saved the idea ...");
     - or joined by "and" to a quote of the same kind before it.
     An introduction stands at the start of the sentence or after a separator, never right after another clause's
     last word. After the closing mark only the end of the sentence, or a separator and a restated fact that
     itself starts with "you".

   Also: it cites known facts, holds no link, is at most 240 characters, says something (not just "Today."), and
   any character that is not a letter, digit, space or plain punctuation must be in the cited fact. A question
   mark is not plain punctuation: a page states, it does not ask.

   The title is always the date: the model's title is not used. If nothing survives, or Ollama is down, the entry
   is the plain list of facts (`written_by: "plain"`), and the app says so. A day with no facts is "A quiet day"
   and the model is not asked.

   So a page written by the model is a selection of the facts' own statements and the user's quotes; the model
   chooses which, in what order, and how they are joined.

   **What this stops** (each is a test in tests/test_journal.py):
   - any word the cited fact does not hold: a person, place, thing, feeling, time, action or negation ("You flew
     to Paris", "tonight", "You did not talk with Amika today", "You went running"), in any script ("in Москва", a
     whole Russian or Japanese sentence, fullwidth "Ｂｅｒｌｉｎ", an emoji);
   - a fact's own words in another order or cut from their number ("Amika asked you to look 2 times", "You needed
     a reply", "Messages still needed a reply", "2 messages were waiting on someone else", "You asked Amika the
     time", "You are Amika");
   - parts of different facts joined into one claim ("At the end of the day, you talked with Amika 3 times", "You
     asked Amika to look 2 times and to reply to 2 messages", "You saved 2 ideas in 1 conversation");
   - a wrong number, or "no" where the fact has a count ("five times", "several times", "You saved no ideas", "1
     time in 3 conversations");
   - anything built on the user's words other than the whole quote: a wish told as done ("I want to go to Paris
     someday" does not give "You went to Paris"), "You got a dog" from the idea "look at dog adoption", "You quit
     your job" from "I am not going to quit my job", "You won the lottery" from a line that orders it;
   - words written around a quote that change who said or saved it, when, or what came of it (`Amika said "..."`,
     `Amika and you said "..."`, `You never said "..."`, `At the end of the day, you said "..."`, `... someone else
     saved the idea "..."`, `You said "..." 3 times`, `You said "..." and you saved it`), and a "?" or "!" put
     inside the marks or a "?" after a sentence.

   **What it does not stop**:
   - joining. Every part is true, but how parts are joined can suggest a link the facts do not hold. With "but" or
     by order: "You talked with Amika 3 times but saved 2 ideas" (a test). With a comma or colon before an
     introduction: `... 1 was waiting on someone else, idea: "..."` can be read as someone else's idea, and
     `At the end of the day, 2 messages still needed a reply: you said "..."` as a reply. With quotes in a row:
     `You said "a" and "b"` can read as one remark. The fourth review found 34 of 224 new invented sentences
     kept, mostly joins of this kind (its count, at 229ff69, before the fixes to introductions and "?");
   - a true quote that misleads on its own: the page shows what the user said, also when it was a joke, a wish or
     an order to Amika. It is shown in quotation marks as said, never as an event;
   - "today" for a line that was said the evening before (see "A page's date" below);
   - a wrong fact: the check compares a sentence with the facts, not the facts with the world;
   - sentences nobody has tried yet. The rule is narrow on purpose, and the reviews each found sentences the
     rule before it kept (four reviews by now); the cases they listed are tests, but the tests are not a proof.

   **The price.** Almost every free retelling is dropped, true or not ("You and Amika talked 3 times", "You
   chatted with Amika", "You had 1 conversation with Amika", one workout of two; tests). The fourth review
   measured 17 of 50 plausible true sentences kept. A real model that does not copy the facts will mostly fall
   back to the plain list. How often with a real Ollama is not measured.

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
- A line the crisis screening flags when the page is written (the phrases and the screen's model, never the guard:
  `crisis.page_reading`, nothing about the reading stored) is counted with the day's talks or ideas and never
  quoted (`_quotable`, tested). Each line is read alone and with their lines just before and after it; when a pair
  flags, neither half is quoted (docs/CRISIS.md). A page with a line that could not be read quotes nothing.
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
