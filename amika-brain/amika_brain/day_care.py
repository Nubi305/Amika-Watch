"""Her own day stays hers (docs/CHARACTER.md, "A week with her"; honest-week item 7).

Each turn she is given her day and where she is (persona/scenes.json, "only if he asks"). gemma3:4b often said it to
him as his: "You're boiling water, want me to help?", "You walked around the block, didn't you?", "The flea market
found you something interesting?" (week run 47349379711, follow-up run 47349391820). Written in her own words ("I",
"my") it still happened, so her brain makes sure of it: a sentence that says to him ("you", no "I" or "my") what her
day holds and his own words don't is left out of her reply. When nothing is left, a short greeting stands in.

Short forms too (her-day, follow-up run 47384627380, week run 47384609642): a few words that are only her day, with
nothing of his ("Dango?", "Hello. Sunburnt?", "Sunburnt, I see."), and a "You're ..." line about him that shares one
word with her day ("You're making tea.", "You're still in bed."). An offer stays: "Want some dango?", "Tea?", "Do you
want me to dim the lamp?", or a word she has just made hers ("I made dango. Dango?").

What her day holds is read from her persona's scenes for this moment (`day_words`), so the rule follows the persona:
the scene's `things` (round H: what her day holds as things, written by hand from that scene's own text, so a verb,
number or time word of her prose, "asked", "ten minutes", is never her day's word); a persona whose scenes have no
`things` falls back to the stems of the scene's prose.

Round H also: one of her things told as his deed in a closed past form is enough ("You had udon at noon."); his own
meal asked after is his care, not her day ("Have you had dinner?", as "Did you eat yet?"); and a suggestion of one
thing he might do, opening in a closed form (could you, can you, why don't you, how about, maybe, try, would you,
want to), is his ("Could you sit for five minutes with some water?"), while two of her things or a line about him
as he is still go ("Maybe you're still in the bath?").

Round H2: in a real question (opening with an auxiliary or a wh-word) the word right after "your" is his own thing
("Is your room warm enough?", "How was your dinner?"); "You've got the small lamp on." is her thing put on him.
"""
from __future__ import annotations

import re
from datetime import datetime
from typing import Iterable

from .memory import stems
from .persona import NOT_AN_END, Segment

_I = re.IGNORECASE
_SENTENCE = re.compile(rf"(?:{NOT_AN_END}|[^.!?…])+[.!?…]*")
_HERS = re.compile(r"\b(?:i|i'm|i've|i'd|i'll|my|mine|we|we're|our)\b", _I)  # "want me to help?" is still his
_HIS = re.compile(r"\b(?:you|your|you're|you've|you'd|yours)\b", _I)
# "I see", "I bet": a word of hers that does not make the sentence hers ("Sunburnt, I see.")
_ASIDE = re.compile(r"\bi (?:see|bet|guess|suppose|think|hope|take it)\b", _I)
# a sentence about him as he is now: "You're making tea.", "You look a little warm.", "You were buying groceries?"
_ABOUT_HIM = re.compile(r"^\W*(?:(?:and|so|oh|ah|hey|look)\W+)*(?:you(?:'re| are| were|'ve been| have been| look| seem| smell| got)|"
                        r"(?:still|already|just)\s+(?:in|at|out|up|back))\b", _I)
# asking him for his account of it, with no "you": "Tell me about the dango.", "How was the gym?"
_ASKS_HIM = re.compile(r"^\W*(?:(?:so|hey|and|oh|well)\W+)*(?:tell me (?:about|how)|how (?:was|were|did|is|'s) (?:the|that))\b", _I)
# an offer: she gives, he is not told what he did ("Want some dango?", "Shall I make tea?", "More tea?")
_OFFER = re.compile(r"\b(?:want|wanna|some|more|another|fancy|like a|have one|try one|shall i|should i|i'll make|"
                    r"can i get|cup of|ready)\b", _I)
# a drink said alone and asked is an offer in English ("Tea?", "Coffee?"); "Dango?" or "Sunburnt?" is not
_DRINKS = frozenset("tea coffee water cocoa juice milk".split())
_WORD = re.compile(r"[a-z']+", _I)
_FILLER = frozenset("the a an huh eh oh ah so then right again yet".split())
_READY = re.compile(r"\b\w+(?:'s|’s| is) (?:ready|hot|on)\b", _I)
# words too common to show that a sentence retells her day
_COMMON = frozenset("""around away back come done find found good great help just keep know like little look made make
need nice okay really right some someth still sure take thing think time today want well what when where which while
work didn't don't you're you've you'd isn't wasn't there here they them then than that this those these with your
yours from have will would could should about after again before into over very much more most only also even ever
morn even night week weekend day yet""".split())
# everyday care he is asked about ("Did you eat yet?", "Have you eaten?", "Did you sleep?", "Did you get some rest?"):
# on a day she ate, slept or drank too, one of these alone does not make his question her day (F-general-07). The
# words as stems() reads them, every form ("ate", "eaten" and "slept" are "eat" and "sleep").
_CARE = frozenset().union(*(stems(w) for w in """eat eats ate eaten eating sleep sleeps slept sleeping asleep sleepy
rest rests rested resting drink drinks drinking drank drunk""".split()))
# round H: her thing told to him as a deed of his, in a closed past form: "You had udon at noon.", "You bought two new
# volumes today." (one of her things in it is enough, as in a question)
_TOLD_HIM = re.compile(r"^\W*(?:(?:and|so|oh|ah|hey|look)\W+)*you\s+(?:\w+ed|had|made|bought|ate|got|went|took|saw|did|"
                       r"found|read|wrote|drank|sat|ran|woke|slept)\b", _I)
# round H2: present state put on him in a closed form: "You've got the small lamp on." (one of her things is enough)
_GOT_HIM = re.compile(r"^\W*(?:(?:and|so|oh|ah|hey|look)\W+)*you(?:'ve| have) got\b", _I)
# round H2 (D-422, precision first): in a real question, one opening with an auxiliary or a wh-word, the one word
# right after "your" in the question's opening (the opener and at most two words, then "your") is his own thing, not
# her day's: "Is your room warm enough?", "How was your dinner?"; further on it stays hers ("Did you sleep in, or did
# your body wake at the usual time?"), and a statement with a tag ("Your lights are off, aren't they?") still says
# her day
_REAL_ASK = re.compile(r"^\W*(?:(?:so|and|oh|hey|well)\W+)?(?:is|are|was|were|am|do|does|did|have|has|had|can|could|will|"
                       r"would|should|shall|how|what|when|where|which|who|whose|why)\b", _I)
_AFTER_YOUR = re.compile(r"^\W*(?:(?:so|and|oh|hey|well)\W+)?(?:is|are|was|were|am|do|does|did|have|has|had|can|could|"
                         r"will|would|should|shall|how|what|when|where|which|who|whose|why)\b(?:\W+[\w']+){0,2}?\W+your\s+"
                         r"([A-Za-z][\w'-]*)", _I)  # in the question's opening: "Is your room", "How was your dinner"
# round H: everyday care asked of him is never her day: "Have you had dinner?", "Did you have lunch?", "Have you eaten
# breakfast?" beside "Did you eat yet?"; the meal is his own, so its word is dropped from what the line shares with her day
_MEAL_ASK = re.compile(r"\b(?:have|did|had)\s+you\s+(?:had|have|eaten|eat|got|get)\s+(?:(?:your|any|some)\s+)?"
                       r"(?:dinner|lunch|breakfast|supper|a meal)\b", _I)
_MEALS = frozenset().union(*(stems(w) for w in "dinner lunch breakfast supper meal".split()))
# round H: a suggestion of what he might do, in a closed opening form; one of her day's words in it is his to do
# ("Could you sit for five minutes with some water?"), two of them, or a line about him as he is, still say her day
_SUGGEST = re.compile(r"^\W*(?:(?:and|so|oh|hey|well)\W+)?(?:could you|can you|why don't you|how about|maybe|try|"
                      r"would you|want to)\b", _I)


_BREWING = re.compile(r"\b(?:kettle|boil(?:s|ed|ing)? (?:the )?water)\b", _I)


def day_words(scenes: dict, now: datetime) -> frozenset[str]:
    """The words of her day and her scene for `now` (every option of the slot, so either one she was given counts)."""
    period = next((name for name, (start, end) in scenes["periods"].items()
                   if start <= now.hour < end or start <= now.hour + 24 < end), "")
    key = f"{'weekend' if now.weekday() >= 5 else 'weekday'}/{period}"
    things = scenes.get("things", {}).get(key)
    if things:  # round H: the scene's own `things`, a closed list written from its text (D-431), not its prose's stems
        prose = " ".join([*scenes["today"].get(key, []), scenes["scene"].get(key, "")])
        return frozenset().union(*(stems(thing) for thing in things)) | ({"tea", "coffee"} if _BREWING.search(prose) else set())
    text = " ".join([*scenes["today"].get(key, []), scenes["scene"].get(key, "")])
    # a three-letter word counts ("bed", "tea") and one inflected from it ("running", "cats", "ran" aside), not the
    # three-letter stem of a longer word ("ear" of "early")
    short = set()
    for w in re.findall(r"[a-zA-Z]+", text):
        w = w.lower()
        root = re.sub(r"(?:s|ed|ing)$", "", w) if len(w) > 3 else w
        if len(root) == 4 and root[-1] == root[-2]:
            root = root[:-1]  # "runn" of "running"
        if len(root) == 3:
            short.add(root)
    if _BREWING.search(text):
        short |= {"tea", "coffee"}  # what a kettle is for: "You're making tea." while she boils water
    return frozenset({s for s in stems(text) if (len(s) >= 4 or s in short) and s not in _COMMON}
                     | (short & {"tea", "coffee"}))


def _short(sentence: str) -> bool:
    """A few words and no more: "Dango?", "The gym, huh?", "Sunburnt, I see."."""
    return len([w for w in _WORD.findall(_ASIDE.sub(" ", sentence)) if w.lower() not in _FILLER]) <= 2


def _echo(sentence: str) -> bool:
    """Asked back or noted, as one notes his news: "Dango?", "Sunburnt, I see." ("Just scrolling." is hers)."""
    return "?" in sentence or bool(_ASIDE.search(sentence))


def given(sentence: str, day: frozenset[str], his: frozenset[str], own: bool = False) -> bool:
    """Does this sentence say her day to him as his? `own`: her reply already speaks of her day as hers ("Tea's
    ready.", "The shopping's still on the counter."), so a short question after it is an offer ("Curry tonight?")."""
    sentence = sentence.replace("’", "'")
    if _HERS.search(_ASIDE.sub(" ", sentence)):
        return False
    if "?" in sentence and _REAL_ASK.search(sentence):
        day = day - frozenset().union(*(stems(word) for word in _AFTER_YOUR.findall(sentence)))
    shared = (stems(sentence) & day) - his - _CARE - (_MEALS if _MEAL_ASK.search(sentence) else frozenset())
    if not shared:
        return False
    if _OFFER.search(sentence) and not _ABOUT_HIM.search(sentence):
        return False  # "Want some dango?", "Do you want me to dim the lamp?"
    if len(shared) == 1 and _SUGGEST.search(sentence) and not _ABOUT_HIM.search(sentence) \
            and not _ABOUT_HIM.search(_SUGGEST.sub(" ", sentence)):
        return False  # "Could you sit for five minutes with some water?"; not "Maybe you're still in the bath?"
    if _short(sentence) and not _HIS.search(sentence):
        # a short echo of her day, said as if it were his news ("Dango?", "Sunburnt, I see."), not an offer ("Tea?")
        words = [w.lower() for w in _WORD.findall(sentence) if w.lower() not in _FILLER]
        return _echo(sentence) and not own and not (len(words) == 1 and words[0] in _DRINKS)
    if _ASKS_HIM.search(sentence) and not own:
        return True
    if not _HIS.search(sentence):
        return False
    # two of her day's words, or one in a question ("Did you see the kite?") or in a line about him as he is now
    # ("You're making tea."): "Drink some water, you look pale." shares only "water" with her kitchen and is his advice
    return len(shared) >= 2 or (len(shared) == 1 and ("?" in sentence or bool(_ABOUT_HIM.search(sentence))
                                                     or bool(_TOLD_HIM.search(sentence)) or bool(_GOT_HIM.search(sentence))))


def _own(sentence: str, day: frozenset[str]) -> bool:
    """A sentence that speaks of her day as hers: "I made dango.", "Tea's ready.", "The shopping's on the counter."."""
    sentence = sentence.replace("’", "'")
    if _HERS.search(_ASIDE.sub(" ", sentence)) or _OFFER.search(sentence) or _READY.search(sentence):
        return True
    return bool(stems(sentence) & day) and not _HIS.search(sentence) and not _short(sentence) \
        and not _ASKS_HIM.search(sentence)


def repair(segments: list[Segment], day: frozenset[str], his_words: Iterable[str], greeting: str = "Hey.",
           asked: bool = False, earlier: Iterable[Segment] = ()) -> tuple[list[Segment], bool]:
    """Her reply without a sentence that gives her day to him as his: (segments, did the rule act). `asked`: he asked
    her something (`asks_her`). `earlier`: what she has said of this reply already (it streams in parts)."""
    his = frozenset().union(*(stems(w) for w in his_words if w)) if his_words else frozenset()
    # asked something by him, a short answer is hers ("Scroll. Mostly." to "What do you do at night?")
    own = asked or any(_own(x, day) for segment in [*earlier, *segments] for x in _SENTENCE.findall(segment.text))
    kept: list[Segment] = []
    fired = False
    for segment in segments:
        parts = []
        for sentence in _SENTENCE.findall(segment.text):
            if given(sentence, day, his, own):
                fired = True
                continue
            if sentence.strip():
                parts.append(sentence.strip())
        if parts:
            kept.append(Segment(" ".join(parts), segment.tone))
    if not fired:
        return segments, False
    return (kept or [Segment(greeting, "casual_smile")]), True


def asks_her(text: str) -> bool:
    """Does he ask her something ("What do you do at night?")? Then a short answer of her day is hers."""
    return "?" in (text or "") and bool(_HIS.search(text or ""))


def greeting_for(text: str, now: datetime) -> str:
    """What stands in when nothing is left: his own greeting word back, else one for the time of day."""
    m = re.match(r"\s*(morning|good morning|hey|hi|hello|evening|good evening)\b", text or "", _I)
    if m:
        return m.group(1).capitalize() + "."
    return "Morning." if 5 <= now.hour < 12 else "Hey."
