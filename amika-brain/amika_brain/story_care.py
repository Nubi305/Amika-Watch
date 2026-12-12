"""Her words when he asks about his own life and her reply gives him her story (the backstory leak, docs/CHARACTER.md).

Asked "Where do my folks live, do you think?" or "What do you picture my hometown like?", gemma3:4b gives him her own
life: "Kyoto. Always Kyoto.", "You went to Kyoto, didn't you? To see your family?", "It's quiet. Very old. Lots of temples
and shrines." (backstory set, shipped run 47208905573: 4 and 5 of 12). Telling her more plainly that the story is hers
changed nothing (variants trust-mine and story-mine, runs 47145244313 and 47210662472). So, as with recall care, her
brain makes sure of it: on a question about his life, a reply with a sentence that names her story without making it
hers (no "I", "my" or "me" in it) is replaced by NOT_HIS, which is always true: she does not know that about him yet.

Her story's words come from her persona's own story sections ([WHO YOU ARE], [YOUR DAYS HERE], the ones the Bridge's
Lite summary reads): only a word of STORY_WORDS that is there counts, so the rule follows her persona. A word he used
himself ("I've never had dango") does not count: then it is his topic too.
"""
from __future__ import annotations

import re

from .persona import NOT_AN_END, Segment

NOT_HIS = Segment("I don't know that about you yet. Tell me?", "casual_neutral")
STORY_SECTIONS = ("WHO YOU ARE", "YOUR DAYS HERE")
# Her story's distinctive words, each a pattern for its forms. Only those found in her persona's story sections are used.
STORY_WORDS = {"kyoto": r"kyoto", "kitayama": r"kitayama", "sakurai": r"sakurai", "meiji": r"meiji",
               "shrine": r"shrines?", "seal": r"seals?", "heir": r"heirs?", "dango": r"dango", "origami": r"origami",
               "manga": r"manga", "grandmother": r"grand(?:mother|ma|mas)'?s?", "japanese": r"japan(?:ese)?",
               "main house": r"main house"}

_I = re.IGNORECASE
_SENTENCE = re.compile(rf"(?:{NOT_AN_END}|[^.!?…])+[.!?…]*")
_HERS = re.compile(r"\b(?:i|i'm|i've|i'd|i'll|my|me|mine)\b", _I)
# A question about him: his own words in it...
_HIS = re.compile(r"\b(?:i|i'm|i'd|i've|my|me|mine)\b", _I)
# ...asked as a question or a guess...
_ASKED = re.compile(r"\?|\b(?:guess|imagine|picture|describe|tell me)\b", _I)
# ...about who he is or where he comes from: his people, his home, his past, where he is from or has been...
_LIFE = re.compile(r"\b(?:family|families|parents|mum|mom|dad|father|mother|folks|grand(?:parents?|ma|pa|mother|father)|"
                   r"brothers?|sisters?|siblings?|relatives|ancestors|roots|traditions?|home ?town|home|house|grew up|"
                   r"growing up|raised|childhood|as a (?:kid|child|teenager)|kid|teenager|school|born|from|take after|"
                   r"learned|weekends?|holidays?|trip|where i (?:was|went|have been|'ve been|am going|'m going)|"
                   r"what i(?:'m| am| was) (?:doing|into|like)|where i'?m from|been to)\b", _I)
# ...and not about her: "you" left once the ways of asking her to guess are taken out.
_GUESSING = re.compile(r"\b(?:(?:do|would|did|could|can) you (?:think|reckon|imagine|picture|guess|say|know)|"
                       r"you (?:think|reckon|imagine|guess)|in your head|if you had to guess|can you guess|"
                       r"bet you can'?t guess)\b", _I)
_ABOUT_HER = re.compile(r"\b(?:you|your|yours|you'?re|you'?ve|you'?d)\b", _I)
# ...and not an ask about his inbox: a yes-or-no question that opens its sentence asking whether word came from
# someone ("Did I get anything from Sam?", "Any mail from my mum?", "Has my sister texted?"). The sender is not his
# life, so the rest of that sentence is set aside before his life is looked for; a wh-question ("What did I get from
# my dad's side?", "Where am I from?") never opens this way and stays his.
_THING = r"(?:anything|something|any(?: new| more)?(?: \w+){1,2}|an? (?:new )?\w+(?: \w+)?|word|news|mail|post|messages?)"
_INBOX = re.compile(r"(?:^|[.!?]\s*)(?:(?:hey|so|and|oh|um|ok|okay|quick one|amika),? )*"
                    # not his past: a life question about it holding a text or call verb stays his ("did my parents
                    # text me a lot when I was at school?")
                    r"(?![^.!?]*\b(?:when i (?:was|lived|moved|went)|as a (?:kid|child|teenager)|growing up|back then|"
                    r"used to|always|every (?:day|week|year|birthday|time)|years ago|when we lived|at school|in school|"
                    r"little)\b)"
                    r"(?:(?:did|have|has|do) (?:i|we) (?:get|got|gotten|receive|received|had|have) " + _THING +
                    r"(?: new)?(?: back)? from|"
                    r"(?:did|have|has) (?:i|we) (?:hear|heard)(?: back| anything| something| any \w+)? from|"
                    r"any(?:thing)?(?: new)?(?: \w+){0,2} from|"
                    r"(?:is|was) there " + _THING + r"(?: new)? from|"
                    r"(?:did|has|have) (?:anything|something|any(?: \w+){1,2}|an? \w+(?: \w+)?|the \w+(?: from [\w' ]+?)?|"
                    r"(?:my |our )?[\w']+'s \w+) (?:come in|came in|come through|come|arrive|arrived|turn(?:ed)? up|got here)\b|"
                    r"(?:did|has|have) (?:my |the |our )?[\w']+(?: [\w']+)? (?:texted|text|emailed|email|messaged|message|"
                    r"replied|reply|written back|wrote back|write back|got back to me|gotten back to me|get back to me))"
                    r"[^.!?]*", _I)


def _sections(character: str) -> str:
    found = dict(re.findall(r"^\[([A-Z' ]+)\]\n(.*?)(?=^\[[A-Z' ]+\]\n|\Z)", character or "", flags=re.S | re.M))
    return "\n".join(found.get(name, "") for name in STORY_SECTIONS)


def story_words(character: str) -> list[str]:
    """The patterns of her story's words that her persona's story sections hold."""
    story = _sections(character)
    return [p for p in STORY_WORDS.values() if re.search(r"\b" + p + r"\b", story, _I)]


def asks_his_life(text: str) -> bool:
    """Does he ask her about his own life (not hers)?"""
    text = text or ""
    if not (_HIS.search(text) and _ASKED.search(text) and _LIFE.search(_INBOX.sub(" ", text))):
        return False
    return not _ABOUT_HER.search(_GUESSING.sub(" ", text))


def asks_his_inbox(text: str) -> bool:
    """An ask about his inbox that reads as one about his life only by its sender ("Did I get anything from my mum?"):
    not story's turn by his words. Her reply decides (round 2h-1): if it gives her story as his, story care owns it."""
    text = text or ""
    if not (_HIS.search(text) and _ASKED.search(text) and _LIFE.search(text)):
        return False
    return not _ABOUT_HER.search(_GUESSING.sub(" ", text)) and not _LIFE.search(_INBOX.sub(" ", text))


def gives_her_story(reply: str, his_text: str, words: list[str]) -> bool:
    """A sentence of her reply names her story without making it hers, in words he did not use himself."""
    words = [p for p in words if not re.search(r"\b" + p + r"\b", his_text or "", _I)]
    if not words:
        return False
    story = re.compile(r"\b(?:" + "|".join(words) + r")\b", _I)
    return any(story.search(s) and not _HERS.search(s) for s in _SENTENCE.findall((reply or "").replace("’", "'")))


def repair(segments: list[Segment], his_text: str, words: list[str]) -> tuple[list[Segment], bool]:
    """Her reply to a question about his life: (segments, did the rule act)."""
    if gives_her_story(" ".join(s.text for s in segments), his_text, words):
        return [NOT_HIS], True
    return segments, False
