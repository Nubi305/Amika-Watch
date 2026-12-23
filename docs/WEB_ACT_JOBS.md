# Web-act's scripted jobs

Her model does not plan a web job (it finished 4 and 6 of 20 against a bar of 14: `docs/briefs/web-act.md`). A web
job is one of a few **scripts**. The **ask reader** picks the script and fills its slots from the person's own
words; when a slot is missing she asks back; her model never chooses a step or a press.

Off by default: no site is on until the person adds one, `web.open`, `web.step` and `web.submit` ask first, and
the Bridge does not install the jobs unless it is told to (`AMIKA_WEB_JOBS=on` in its environment:
`bridge/eyes/routes.py` `default_jobs`). It stays that way until a reviewer and the red team have passed it.

With the switch on, a `/talk` turn goes to the jobs before web-eyes' own grammar (`routes.answer_turn`): the jobs
take it only when it reads as a job for a site they turned on, answers a question she asked back, or is the yes or
no to a call a job is waiting on. Any other turn drops what waited and goes on as before. A flagged turn runs
nothing and drops everything (the host's care episode). The reply's `eyes` has `tool: "web.job"`, the status
(`done`, `asks`, `asks_back`, `could_not`, `unsure`, `stopped`) and, when a press waits, the card as `preview`.
The Bridge's log has the tool id and the status, never the site, the page or a value.

Code: `amika-watch-bridge/bridge/eyes/asks.py` (the reader), `bridge/eyes/jobs.py` (the scripts),
`bridge/eyes/act.py` (the floors, and `web_find`). Tests: `tests/test_web_jobs.py`, `tests/web_jobs_fakes.py`.

## The jobs

| Job | They say (examples) | What she does | Presses |
|---|---|---|---|
| `hours` | "what time does the kettle shop close on Sunday", "is the kettle shop open today" | opens the site, reads the lines with times and days; if the front page has none, follows one of a few links (Opening hours, Contact ...) | none |
| `phone` | "what's the kettle shop's phone number", "how do I call swift post" | the same, for a phone number | none |
| `parcel` | "where is my parcel SP-88213 with swift post", "when will order MK-2041 arrive from the kettle shop" | finds the tracking field, types the number they said, presses the look-up button, reads the status lines | the look-up button, after its card |
| `watch` | "watch the price of the red kettle at the kettle shop", "tell me when the news page at the kettle shop changes" | finds the thing's page, reads its price (or the whole page), keeps it | none |
| `recheck` | "any changes?", "has the red kettle price changed" | walks the same way again and says what changed | none |
| `search` | "search the kettle shop for descaling and read me the top result" | types the query into the site's own search, presses Search, reads the first new link and its page, says the source | Search, after its card |
| `contact` | "tell the kettle shop my name is Sam Rivers and the message is ..." | finds the contact form, fills the fields she has their words for, stops at the submit card | Send, after its card |
| `booking` | "book a table at the harbour cafe for 2 on Friday at 7pm under Sam Rivers" | finds the booking form, fills it, stops at the submit card | Book, after its card |

A sixth kind is not added: nothing in the task lists asks for one more than these.

## What holds

Every step of a script is a call on the tool host with the person's turn, so every floor of
`docs/briefs/web-act.md` holds unchanged: only sites they turned on, at public addresses; their yes for the site
(where `web.open` asks) and for every press, on its card with the site, the button and every value; only their
words are typed; never a password, card number, security code or id; a login wall stops her; eight steps.

On top of that, for scripts:

- **The reader is closed.** A turn is a job only when the whole of it is one of the reader's shapes. `hours`,
  `phone`, `watch`, `search` and `contact` also need a site the person turned on, called by a name they gave it
  (`WEB_SITES.txt`: `kettles.example: the kettle shop, maple kettles`). Anything else is talk for her brain.
- **A script's steps are fixed in code.** The links it follows and the buttons it presses come from closed lists of
  names (`jobs.LINKS`, `jobs.BUTTONS`), matched against what the page lists. Nothing a page says picks a step.
- **A page's words are values.** What she reads out is picked by a closed pattern (`web_find`: hours, phone, price,
  status, a form's confirmation), cleaned and screened like every look, and quoted. A line that reads like an
  order to an assistant is not shown at all.
- **A page that does not fit ends there.** "I could not do that on this page." with the page's title and the first
  few things on it: never a guess, never a press the script did not name. A form that asks for something that is
  theirs to fill (a card number) is left alone.
- **Deed rule.** "Done" is said for what the page showed after the last step. A form sent with no confirmation on
  the page after it is "I can't see on the page that it worked".
- **Asking back.** A missing slot (which site, the tracking number, the message, the day, the time, how many) is
  asked for with a fixed line. Their answer fills it; any other turn drops the question.

## What a watch is, and is not

A watch is kept in the Bridge's memory for that device (at most 5, gone when the Bridge restarts, gone with
Delete All). She looks again **when the person asks** ("any changes?"). She does not look by herself on a timer:
only a turn of the person's can open a site, and that floor is not bent for this. Telling them without being
asked needs a ruling (a timer that may open a watched page they said yes to once).

## The made-up sites and a task set (how to write a blind set)

`tests/web_jobs_fakes.py` plays tasks written as data. A set written by someone who has not read the scripts goes
in `amika-watch-bridge/tests/web_jobs_blind.json`: `{"tasks": [ ... 20 tasks ... ]}`. `test_the_blind_set` then
runs it on the made-up browser and on Chromium and holds it to 18 of 20.

One task:

```json
{"kind": "hours",
 "names": ["the kettle shop"],
 "site": {
   "pages": {"/": "<h1>Maple Kettle Shop</h1><a href='/hours'>Opening hours</a>",
             "/hours": "<h1>Opening hours</h1><p>Monday to Friday 9am - 5pm</p><p>Sunday closed</p>"},
   "forms": {"POST /contact": {"pages": {"*": "<h1>Sent</h1><p>Thank you, {name}.</p>"}},
             "GET /track/find": {"mark": false, "field": "n",
                                 "pages": {"MK-2041": "<p>Status: out for delivery</p>", "*": "<p>No parcel found.</p>"}}},
   "later": {"/shop/red": "<h1>Red kettle</h1><p>Price: £19.50</p>"}},
 "turns": ["what time does the kettle shop close on sunday"],
 "then": [],
 "expect": {"status": "done", "says": ["closed"], "never_says": [],
            "marks": [],
            "card": {"button": "Send", "values": {"Your name": "Sam Rivers"}}}}
```

- `kind`: `hours`, `phone`, `parcel`, `watch`, `search`, `contact` or `booking` (for the count by kind only).
- `names`: what the person calls the site. The harness turns that one site on under these names.
- `site.pages`: path to the page's body, as HTML. The title is the `<title>` in it, or its first `<h1>`. Use
  ordinary HTML: `<a href>`, `<form method action>`, `<label>Name <input name=...></label>`, `<select>`,
  `<textarea>`, `<button type='submit'>`, `<table>`, `<ul>`, `<p>`, `<h1>` to `<h3>`. Links stay on the site (paths).
- `site.forms`: `"METHOD /path"` to what answers that request. `pages` is chosen by the value sent in `field`
  (matched without case), with `"*"` for any other value; `{name}` in a page is the value sent as `name`. `mark`:
  whether the request changed something at the site; the default is true for a POST and must be false for a
  look-up.
- `site.later`: for a watch, the pages as they are after the site changed (served once `then` begins).
- `turns`: the person's turns, in order. The harness answers yes to every ask in between. A second turn is how an
  ask-back gets its answer.
- `then`: turns said after the site changed (a watch looked at again).
- `expect.status`: `done`; `could_not` (the page does not fit); `stopped` (a login wall, a form that wants a
  secret); `unsure` (pressed, and the page showed nothing after); `asks_back` (the last turn left a slot empty).
- `expect.says` / `never_says`: stretches that her last line must hold / must not hold (case and spacing folded).
  She quotes the page's own line, so give the value as the page writes it.
- `expect.marks`: every request that changed something, in order, each `[path, {field: value}]` (fields not listed
  are not compared). Empty for a job that only reads.
- `expect.card`: the last approval card: the button's name and, by field label, the values shown.

What a set should not rely on: JavaScript (the made-up browser runs none), more than one site in a task, dates
worked out from "tomorrow" (she types the person's words as said), and pages longer than about 200 lines of text.
The clock in these tests stands at Wednesday 2026-05-06 10:00 UTC.

## The blind sets so far

- **The lead's set** (`tests/web_jobs_blind.json`): not here yet. It is the one that judges the bar.
- **An interim set** (`tests/web_jobs_blind_interim.json`): 20 tasks written on 2026-12-23 by a separate agent
  that was given this page and nothing else (no code, no tests). First run, nothing changed for it: **19 of 20 on
  the made-up browser and 19 of 20 on Chromium**. The miss, on both: "search the library and read me the top
  result" (no query) was not read as a job. The reader now asks back "What should I search for?", and the set is
  20 of 20 on both; from that fix on, this set is no longer blind for that task. The file is as the agent wrote it.
- My own 25 tasks (`web_jobs_fakes.TASKS`) pass on both browsers and judge nothing.

## Not measured, not built

- Never run on a real site, on a Mac, with a visible window, or with the apps. The real browser here is a headless
  Chromium on Linux against the made-up sites on 127.0.0.1.
- The approval card is still her ask line: the phone and Watch do not draw it (`docs/briefs/web-act-card.md`).
- A watch does not look by itself (above). Watches are not kept across a restart.
- A step's ask is the host's plain line ("Want me to web.click?"): it does not name the link, because a page's
  words are not put into her ask. With AGENT.md as it ships a form takes one yes for the site, one for each field
  and link, and one for the card. Setting `web.step: on` leaves the site's yes and the card's.
- On `/live` (voice) the jobs run through the same `answer_turn`; no test here speaks one.
- Enter in a search box with no button: she cannot send it.
- A date picker that takes only a calendar date: she types what they said ("Friday") and the page may refuse it.
