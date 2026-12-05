import pytest

from bridge.emotion import (AVATAR_STATES, DEFAULT_EMOTION, VALID_EMOTIONS, Segment, avatar_state_for, clean_spoken,
                            dominant_emotion, drop_repeated_opening, parse_tagged, resolve_emotion, segments_from_brain,
                            split_sentences, tts_language)

# Every one of her 69 emotion keys -> the Watch's avatar state (spec 4.5). The register (polite, casual, serious,
# intimate, whisper) changes how she says it, not the face.
AVATAR_TABLE = {
    "neutral": "talking", "mumbling": "talking", "embarrassed": "talking",
    "smile": "happy", "happy": "happy", "very_happy": "happy", "playful": "happy", "laughing": "happy",
    "relieved": "happy", "caring": "happy", "very_caring": "happy", "shy": "happy", "very_shy": "happy",
    "sad": "sad", "very_sad": "sad", "tearful": "sad", "disappointed": "sad", "tired": "sad", "sleepy": "sad",
    "worried": "sad",
    "angry": "alert", "very_angry": "alert", "frustrated": "alert", "cold": "alert", "jealous": "alert",
    "protective": "alert", "fear": "alert", "anxious": "alert",
    "surprise": "surprised",
}


def test_vocabulary_is_openamikas_69_keys():
    assert len(VALID_EMOTIONS) == 69 and DEFAULT_EMOTION in VALID_EMOTIONS


@pytest.mark.parametrize("key", sorted(VALID_EMOTIONS))
def test_every_emotion_key_has_an_avatar_state(key):
    state = avatar_state_for(key)
    assert state in AVATAR_STATES and state == AVATAR_TABLE[key.split("_", 1)[1]]


def test_states_used_for_her_moods_are_the_watchs_states():
    assert set(AVATAR_TABLE.values()) <= set(AVATAR_STATES)
    assert {avatar_state_for(k) for k in VALID_EMOTIONS} == {"talking", "happy", "sad", "alert", "surprised"}


@pytest.mark.parametrize("tag, key", [
    ("casual_happy", "casual_happy"), ("[casual_happy]", "casual_happy"), ("【whisper_sad】", "whisper_sad"),
    ("Casual Happy", "casual_happy"), ("casual_shy 0.4", "casual_shy"), ("casual_very_shy", "casual_shy"),
    ("serious_very_angry", "serious_very_angry"), ("whisper_playful", "whisper_smile"), ("whisper_angry", "whisper_worried"),
    ("polite_disappointed", "polite_sad"), ("serious_caring", "serious_protective"), ("happy", "casual_happy"),
    ("excited", "casual_very_happy"), ("soft_happy", "intimate_happy"), ("", DEFAULT_EMOTION), (None, DEFAULT_EMOTION),
    ("nonsense", "casual_neutral"), ("surprised", "casual_surprise"),
])
def test_tags_resolve_like_openamikas_po_contract(tag, key):
    assert resolve_emotion(tag) == key


def test_unknown_spelling_still_gets_a_face():
    assert avatar_state_for("whatever") == "talking" and avatar_state_for("Shocked!") == "talking"
    assert avatar_state_for("shocked") == "surprised" and avatar_state_for("crying") == "sad"


def test_tagged_quotes_and_bare_tags_are_speech_her_untagged_thoughts_are_not():
    raw = '[casual_happy]"Hi there!" [intimate_caring 0.5] “How was work?”\n[shy] I missed you.\n我心想：他很累。'
    assert parse_tagged(raw) == [Segment("Hi there!", "casual_happy"), Segment("How was work?", "intimate_caring"),
                                 Segment("I missed you.", "casual_shy")]
    assert parse_tagged("no tags at all") == [] and parse_tagged(None) == []


# Expected values from OpenAmika's own po_contract.extract_deep at eaf2a641 (run once by hand, read-only).
def test_a_tagged_quote_after_her_thought_marker_is_still_speech_as_in_po_contract():
    # Rule 4: "Quotes after the boundary are thought, unless tagged" - OpenAmika speaks these, so the Watch does too.
    assert parse_tagged('[casual_happy]"Hi!"\n我心想：[sad]"secret"') == [Segment("Hi!", "casual_happy"),
                                                                         Segment("secret", "casual_sad")]
    assert parse_tagged('我心想：他很累。[casual_sad]"I hope he rests."') == [Segment("I hope he rests.", "casual_sad")]
    assert parse_tagged('[happy]"a\nb" [sad] c\n我心想：[worried] maybe not') == [
        Segment("a b", "casual_happy"), Segment("c", "casual_sad"), Segment("maybe not", "casual_worried")]


def test_a_bare_tag_stops_at_its_line_end_even_past_a_taken_quote():
    # The quote [happy]"q<newline>" is taken first; the bare [sad] text must still end at the line break.
    assert parse_tagged('[sad] x [happy]"q\n" y') == [Segment("x", "casual_sad"), Segment("q", "casual_happy")]


def test_unclosed_quote_ends_at_the_next_tag():
    assert parse_tagged('[casual_happy]"Hi [casual_sad]"Bye"') == [Segment("Hi", "casual_happy"), Segment("Bye", "casual_sad")]


def test_spoken_text_loses_markers_tags_quotes_and_stars():
    assert clean_spoken('（English）"Well, 【Laugh】 that is *really* [casual_happy] funny.【想想】"') == "Well, that is really funny."
    assert clean_spoken(r"Line one\nline two") == "Line one line two"


def test_segments_from_the_brain_skip_what_is_malformed():
    items = [{"text": "Hello 【Sigh】", "tone": "casual_tired"}, {"text": ""}, "junk", {"tone": "x"}, {"text": "Yes", "tone": None}]
    assert segments_from_brain(items) == [Segment("Hello", "casual_tired"), Segment("Yes", "casual_neutral")]
    assert segments_from_brain(None) == []


def test_repeated_opening_is_dropped():
    segs = [Segment("Oh, good question. The sea is deep.", "casual_happy"), Segment("Bye.", "casual_smile")]
    assert drop_repeated_opening(segs, "Oh, good question.") == [Segment("The sea is deep.", "casual_happy"), segs[1]]
    assert drop_repeated_opening([Segment("Oh, good question.", "casual_happy")], "Oh, good question.") == []
    assert drop_repeated_opening(segs, "") == segs


def test_dominant_emotion_is_most_of_what_she_says():
    assert dominant_emotion([Segment("Oh!", "casual_surprise"), Segment("Let me tell you.", "casual_happy")]) == "casual_happy"
    assert dominant_emotion([Segment("abc", "casual_sad"), Segment("xyz", "casual_happy")]) == "casual_sad"  # tie: earlier
    assert dominant_emotion([]) == DEFAULT_EMOTION


def test_sentences_and_languages_for_the_voice_server():
    assert split_sentences("Hi! You said: hello. Right? 好的。那走吧") == ["Hi!", "You said: hello.", "Right?", "好的。", "那走吧"]
    assert tts_language("Hello there") == "English" and tts_language("こんにちは") == "Japanese"
    assert tts_language("今天天气很好") == "Chinese" and tts_language("Hello 今天天气") is None and tts_language("123") is None


@pytest.mark.parametrize("raw, said", [  # her-day item 5: the Brain's rule (D-238), F-voice-11
    ('[casual_smile]"*smiles* Hi."', "Hi."),
    ('[casual_neutral]"Okay. *laughs*"', "Okay."),
    ('[casual_playful]"You have *taste*."', "You have taste."),
    ('[casual_playful]"Well, *fine*."', "Well, fine."),
    ('[casual_happy]"That is **really** good."', "That is really good."),
])
def test_a_starred_stage_direction_is_not_said_a_starred_word_is(raw, said):
    assert [s.text for s in parse_tagged(raw)] == [said]


def test_a_segment_of_only_a_stage_direction_says_nothing():
    assert parse_tagged('[casual_shy]"*looks away*"[casual_smile]"Fine."') == [Segment("Fine.", "casual_smile")]
