"""Her voice making each sentence as soon as its text is whole (voice.AheadVoice, docs/VOICE.md "No gaps between her
sentences"): made once, in order, taken by the Bridge's request however it cleaned the text, dropped when the turn
stops, made at once when it was never prepared. A stand-in voice with a set time per sentence; no model."""
from __future__ import annotations

import sys
import threading
import time
from pathlib import Path

import numpy as np
import pytest

from amika_brain.emotion import VOICE_MAP
from amika_brain.voice import AheadVoice, sentence_key, voiced_sentences

BRIDGE = Path(__file__).resolve().parents[2] / "amika-watch-bridge"


class Slow:
    """A voice that takes `took` seconds per sentence and remembers what it made, and in which tone."""

    takes_tag = True

    def __init__(self, took: float = 0.05):
        self.took, self.made, self.lock = took, [], threading.Lock()

    def speak(self, text, voice="af_heart", tag=""):
        with self.lock:  # one at a time, as her voices are
            time.sleep(self.took)
            self.made.append((text, tag))
            return np.full(100, float(len(self.made)), dtype=np.float32)


def test_a_prepared_sentence_is_made_once_and_taken_by_the_request():
    inner = Slow()
    voice = AheadVoice(inner)
    assert voice.prepare("Hi there. How was the walk?", "casual_happy") == 2
    first, second = voice.speak("Hi there.", "af_heart", "happy2"), voice.speak("How was the walk?", "af_heart", "happy2")
    assert inner.made == [("Hi there.", "casual_happy"), ("How was the walk?", "casual_happy")]
    assert first[0] == 1.0 and second[0] == 2.0 and voice.hits == 2 and voice.misses == 0


def test_the_request_waits_for_a_sentence_still_being_made_and_none_overtakes_another():
    inner = Slow(took=0.2)
    voice = AheadVoice(inner)
    voice.prepare("One. Two. Three.", "neutral1")
    started = time.perf_counter()
    third = voice.speak("Three.", "af_heart", "neutral1")  # asked first, made third: waits for its turn
    assert 0.5 < time.perf_counter() - started < 1.0 and third[0] == 3.0
    assert [t for t, _ in inner.made] == ["One.", "Two.", "Three."]
    assert voice.speak("One.", "af_heart", "neutral1")[0] == 1.0 and len(inner.made) == 3  # nothing made twice


def test_a_sentence_never_prepared_is_made_at_once_as_before():
    inner = Slow()
    voice = AheadVoice(inner)
    assert voice.speak("Not prepared.", "af_heart", "sad2")[0] == 1.0
    assert inner.made == [("Not prepared.", "sad2")] and voice.misses == 1


def test_the_bridges_cleaning_and_splitting_still_finds_what_was_made():
    sys.path.insert(0, str(BRIDGE))
    from bridge.emotion import clean_spoken, split_sentences

    segment = 'I *really* missed you! "Did you sleep?" Okay… good.'
    inner = Slow()
    voice = AheadVoice(inner)
    voice.prepare(segment, "casual_caring")
    asked = [s for s in split_sentences(clean_spoken(segment))]
    assert len(asked) == len(voiced_sentences(segment)) == 4
    for sentence in asked:
        voice.speak(sentence, "af_heart", VOICE_MAP["casual_caring"])
    assert voice.hits == 4 and voice.misses == 0 and len(inner.made) == 4


def test_the_tone_is_part_of_the_sentence_and_a_voice_without_tones_ignores_it():
    assert sentence_key("Hi.", "happy2") == sentence_key('"hi"', "casual_happy") != sentence_key("Hi.", "sad2")
    inner = Slow()
    voice = AheadVoice(inner)
    voice.prepare("Hi.", "casual_happy")
    voice.speak("Hi.", "af_heart", "sad2")  # the same words in another tone: made again, in that tone
    assert inner.made[-1] == ("Hi.", "sad2") and voice.misses == 1

    class Plain:
        def __init__(self):
            self.made = []

        def speak(self, text, voice="af_heart"):
            self.made.append(text)
            return np.zeros(10, dtype=np.float32)

    plain = Plain()
    toneless = AheadVoice(plain)
    assert not toneless.takes_tag
    toneless.prepare("Hi.", "casual_sad")
    toneless.speak("Hi.", "af_heart")  # the voice server asks it with no tag
    assert plain.made == ["Hi."] and toneless.hits == 1


def test_a_stopped_turn_drops_what_was_not_begun_and_the_request_makes_it_at_once():
    inner = Slow(took=0.2)
    voice = AheadVoice(inner)
    stop = threading.Event()
    voice.prepare("First one. Second one. Third one.", "neutral1", stop)
    time.sleep(0.05)
    stop.set()  # he spoke over her: the turn is dropped while "First one." is being made
    time.sleep(0.3)
    assert [t for t, _ in inner.made] == ["First one."] and voice.dropped == 2
    assert set(voice.made) == {("first one", "neutral")}  # the one already begun is kept, in case it is asked for
    voice.speak("Second one.", "af_heart", "neutral1")
    assert [t for t, _ in inner.made] == ["First one.", "Second one."] and voice.misses == 1


def test_what_is_not_asked_for_is_forgotten():
    voice = AheadVoice(Slow(), keep_s=0.0)
    voice.prepare("Old line.", "neutral1")
    time.sleep(0.1)
    voice.prepare("New line.", "neutral1")
    assert set(voice.made) == {("new line", "neutral")}


def test_a_failed_sentence_is_made_again_by_the_request():
    class Flaky(Slow):
        def speak(self, text, voice="af_heart", tag=""):
            if not self.made and text == "Boom.":
                self.made.append(("failed", tag))
                raise RuntimeError("once")
            return super().speak(text, voice, tag)

    inner = Flaky()
    voice = AheadVoice(inner)
    voice.prepare("Boom.", "neutral1")
    time.sleep(0.1)
    assert voice.made == {} and voice.speak("Boom.", "af_heart", "neutral1") is not None and voice.misses == 1


def test_attributes_of_the_voice_show_through():
    inner = Slow()
    inner.rate, inner.name = 32_000, "genie-tts"
    voice = AheadVoice(inner)
    assert voice.rate == 32_000 and voice.name == "genie-tts" and voice.takes_tag


@pytest.mark.parametrize("text, sentences", [
    ("Hi there. How are you?", ["Hi there.", "How are you?"]), ("...", []), ("Wait… what!", ["Wait…", "what!"]),
    ("", []), ("One.Two.", ["One.Two."]),
])
def test_sentences_are_split_as_the_bridge_splits_them(text, sentences):
    assert voiced_sentences(text) == sentences
