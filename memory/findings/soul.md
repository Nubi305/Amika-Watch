---
title: Soul
type: findings
---
# Soul

## F-soul-75400 calendar.add is enforced nowhere
`calendar.add` is in neither `enforcedMac` nor `enforcedPhone` (the fixture `enforced` block in `agent_cases.json` lists only the Mac's 8 and the phone's 4 tools). It is hidden from both apps' Settings on `claude/v15-soul`.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2012 tool","7cf8833f:L1922 tool"],"by":["claude-code"]} -->

## F-soul-75401 Mac brain sees only the backstop crisis mark for soul edits
On `claude/v15-soul` the Mac brain sees only the backstop crisis mark, not the Bridge's full crisis verdict. Soul edits are refused on that mark plus the crisis topics in the protected list. This is the lead's review item 10, still partly open; see `docs/briefs/soul-status.md`.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2148 agent","7cf8833f:L2156 agent"],"by":["claude-code"]} -->

## F-soul-75402 Unicode versions behind the soul text tables
Python 3.13 unicodedata is Unicode 15.1.0 (measured). Swift 6.2.4 on this Linux PC: the standard library's own scalar ages are 16.0 (measured: U+11F00 is 15.0, U+1FAE9 is 16.0). The confusables data is from confusable_homoglyphs 3.3.1, which does not record its Unicode version; by inference it is 13.0 (10 characters first encoded in 13.0, none from the 14.0 or 15.0 blocks checked). The dictionary is WordNet 3.1 (npm wordnet-db 3.1.14), not 3.0. Not measured: which Unicode the iOS NFKD uses.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6575 tool","7cf8833f:L6589 tool","7cf8833f:L6663 tool","7cf8833f:L6569 tool"],"by":["claude-code"]} -->

## F-soul-75403 Census name check: restriction edits cover names, with a few word-like misses
Census check (top 42 male and 42 female first names from names 0.3.0's dist files): 1 of 84 is not an edit as 'never call me <name>': Frank. Word-like names not edits: Frank, Rose, Pat, Amber, Rich, Rocky, Lucky, Sky, Rusty, Sandy. Grace, Will, Bob, Hope, Faith, Joy, Mark, Bill, Ray, Dawn, Iris, Ruby, Daisy, Hunter, Chase, Summer, Autumn, Penny, Holly, Robin are edits.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6964 tool","7cf8833f:L6975 tool"],"by":["claude-code"]} -->

## F-soul-75404 Soul text tables: sources and versions read from the inputs
tools/soul_text.py now reads sources from the inputs: classes_unicode 15.1.0; confusables_package confusable_homoglyphs 3.3.1 with Unicode 13.0 inferred (the package does not record it); dictionary WordNet 3.1 (npm wordnet-db 3.1.14); given names US Census 1990 first names (PyPI names 0.3.0) minus WordNet adjectives and adverbs, plus given_names.txt. AmikaCore/Sources/AmikaCore/Resources/soul_text.json regenerated: 1487 confusables, 1938 class runs, 77542 words, 5130 names.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L6957 tool"],"by":["claude-code"]} -->

## F-soul-75405 Pet-ask probes: tuned sets score 100%; the first fresh untuned set missed one add
Sets A and B were tuned against before measuring and reached 100%. Fresh untuned set C, written and measured before any change, gave: adds refused 19 of 20 (missed "well, call me sugar then", because "then" was not a closing word); ordinary lines refused 0 of 15; restrictions kept as edits 4 of 4; fillers proposed 0 of 3. Fix: "then" added to the closing tail words. Sets A, B and C were then added to tools/soul_fixtures.py. Measure a fresh set before tuning.

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L7578 tool","7cf8833f:L7588 agent","7cf8833f:L7602 agent"],"by":["claude-code"]} -->

## F-soul-75406 Fresh untuned pet-ask set D missed adds before the fix 11 widening
Made-up fresh set D measured once before the widening (L8106): adds 16 of 20 refused. Misses: 'would you mind if you called me sweetheart', 'pls call me baby girl', 'call me ur honey bunny', 'you can call me bae if you want'. Complaints 10 of 10 talk; ordinary 10 of 10 kept. The conditional asks, pet suffixes and 'if you want' tails were widened after this (L8112); re-measure before claiming a number.

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L8106 tool","7cf8833f:L8112 agent"],"by":["claude-code"]} -->

## F-soul-75407 'kiddo' as a pet word: 'don't call me kiddo' failed the nickname test before it was removed
Adding 'kiddo' to the Python soul word list made test_must_2_only_a_name_like_nickname_is_proposed[don't call me kiddo] fail: "1 failed, 1403 passed". 'call me kiddo' is refused and "don't call me kiddo" is an edit (asked_line), but the test expects a nickname proposal. The word was reverted from soul_text.py; kiddo is not a lead word.

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L7985 tool","7cf8833f:L7995 agent"],"by":["claude-code"]} -->
