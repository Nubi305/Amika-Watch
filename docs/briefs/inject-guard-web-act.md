# When web-act joins: what must change beside inject-guard

Tried on 2026-12-23 in a scratch copy: `claude/v15-inject-guard` with `origin/claude/v15-web-act` (`810001c4b` and the
notes after it) merged in, then the edits below. With them the web-act, jobs, gate, hands, eyes, inject and ordinary-days
tests passed (1073 passed, 146 skipped). Nothing was pushed, and web-act's branch was not edited. Real browser: not run.

Conflicts: `bridge/eyes/routes.py`, `bridge/hands/__init__.py`, `docs/MAC_HANDS.md`. Keep both sides, except:

1. **`bridge/eyes/routes.py`**: `agent_gate._home(state)` and `gate._home(state)` (in `default_act` and `default_jobs`)
   become `home_of(state)`. In `answer_turn` keep our `turn_id = ...` line first and give the jobs' `Turn` `id=turn_id`,
   not a second uuid.
2. **`bridge/hands/__init__.py`, `Hands.call`**: `_trusted` takes the turn only (web-act's `now` and `TAINT_NO_ID` go). Then:
   ```python
   inside = tool.after_untrusted and turn.trusted  # a step inside the site they opened
   trusted = self._trusted(turn) or inside
   ...
   steered = not inside and (not tool.read_only and not tool.opens_found or tool.reaches_out) and ...
   ```
   Without `not inside` every click and typed word asks, since the page she just looked at is outside text.
   `web_open` has no `after_untrusted`, so an address her model chose still asks while the mark is on; `web_submit` always asks.
3. **The hold in `Hands.call`**: our `steered` ask and `private.hear(asked)` first, then web-act's `data` with its `card`.
4. **`bridge/eyes/jobs.py`**, where the job calls the host: the site comes from `WEB_SITES.txt` by the person's own words, so
   `web_open` gets `replace(turn, given=(*turn.given, args["url"]))`. Without it every job asks before opening its site
   while the mark is on, which is always with calendar context on.
5. **Tests.** `tests/test_inject_ways_in.py`: add `web_look`, `web_check`, `web_find`, `web_open`, `web_click`, `web_type`,
   `web_pick`, `web_back` and `web_submit` to `OTHERS_WORDS` (each gives back a page's words, `untrusted=True`).
   `tests/test_web_act.py` `open()`: give the turn `given=(self.base + path,)`. One new test: with the mark on, a
   `web_open` on a turn that said only "thanks" is held (seen in the trial).
6. **`tools/web_act_bites.py`**: three entries (the exception for their own turn, the exception itself, and a press that
   asks with its card) name `Hands.call` lines that changed: point them at the new ones, or they report NOT FOUND. "a
   page's line cannot close her quote" slips: `untrusted.clean` here takes double quotes out too, a second fence.
