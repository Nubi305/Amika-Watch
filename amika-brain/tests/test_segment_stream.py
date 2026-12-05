"""The stream says what parse_reply says, however her reply is cut into pieces (her-day round 5, F-general-02).

Week run 47449961731 (seed 2, splice, d3-04): a tag between curly quotes, `...okay?“[casual_caring]”Let me...`, was
spoken "Oh, Sam! [casualcaring]" by the stream while parse_reply read it right. All replies below are made up."""
import random

import pytest

from amika_brain.persona import SegmentStream, parse_reply

REPLIES = [
    '[casual_happy]"Morning. The kettle\'s on."',                                    # straight quotes
    '[casual_smile]“Hey, you’re back.”[casual_shy]“I missed the noise.”',            # curly quotes
    '[casual_concerned]"Oh no. Are you hurt?“[casual_caring]”Sit down, I\'ll get ice.”',  # a tag between curly quotes
    '[casual_playful]"Lost again? “[casual_neutral]Third time this week, Dario.”',   # a tag inside an open quote
    '[whisper_sleepy]"Once there was a quiet pond…“[whisper_sleepy]…and it never froze.”',
    '[serious_worried]"That sounds high. [pause] Call the clinic first. Better safe."',  # a bare tag mid-quote
    '[casual_neutral]"Mixed quotes here.” [casual_happy]「うん。」 [casual_smile]“Fine."',
    '[intimate_caring] no quotes at all, just words [casual_sad]"and one quote."',
    'Before any tag. [casual_happy]"After it."',
    '[casual_excited]"Yes! Yes!" *jumps* "Again!"',
    '[casual_neutral]"Almost done." [',                                               # a dangling bracket
    '[casual_neutral]"Cut off mid-tag. [casual_',
    '[casual_neutral] Words, then a dangling [',
    '[casual_happy]"One."[casual_smile]"Two."[casual_shy]"Three."[casual_sad]"Four."[casual_neutral]"Five."',
    '[casual_happy]"Hi." I think to myself: not this part.',
]


def said(segments) -> str:
    return " ".join(" ".join(s.text for s in segments).split())


def fed(reply: str, pieces: list[str], split_first) -> list:
    stream = SegmentStream(split_first)
    out = [s for piece in pieces for s in stream.feed(piece)]
    return out + stream.finish()


def cuts(reply: str, seed: int) -> list[list[str]]:
    """One character at a time, cut in two at every boundary, and random sizes."""
    ways = [list(reply)] + [[reply[:i], reply[i:]] for i in range(len(reply) + 1)]
    rng = random.Random(seed)
    for _ in range(20):
        pieces, i = [], 0
        while i < len(reply):
            n = rng.randint(1, 9)
            pieces.append(reply[i:i + n])
            i += n
        ways.append(pieces)
    return ways


@pytest.mark.parametrize("split_first", [False, True, "clause"])
@pytest.mark.parametrize("reply", REPLIES)
def test_the_stream_says_what_parse_reply_says_however_the_reply_is_cut(reply, split_first):
    want = said(parse_reply(reply))
    for pieces in cuts(reply, len(reply)):
        got = fed(reply, pieces, split_first)
        assert said(got) == want, (pieces, split_first)
        assert not any("[" in s.text or "]" in s.text for s in got), (pieces, split_first)


def test_a_tag_between_curly_quotes_is_never_said():
    reply = REPLIES[2]
    assert said(parse_reply(reply)) == "Oh no. Are you hurt? Sit down, I'll get ice."
    assert [s.tone for s in fed(reply, list(reply), False)] == ["casual_worried", "casual_caring"]
