"""Writes her turn's rule tables and patterns into AmikaCore (BrainRules.swift), so the iPhone runs her turn with the
same words as amika-brain: persona.py's reply reader, emotion.py, context_guard.py, crisis_care.py, recall_care.py,
story_care.py, canon_care.py, day_care.py, memory.py's stems, and the Bridge's notes (openamika.py, sanitize.py,
moments.py). docs/briefs/phone-turn.md. Run after changing any of them:

  python amika-brain/tools/gen_brain_swift.py            write BrainRules.swift
  python amika-brain/tools/gen_brain_swift.py --check    exit 1 when BrainRules.swift is behind

amika-brain/tests/test_brain_swift.py fails while the Swift file is behind. Each pattern is written with its Python
flags; `\\Z` becomes ICU's `\\z` (ICU's `\\Z` also matches before a final line break, Python's does not).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPO = ROOT.parent
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(REPO / "amika-watch-bridge"))

from amika_brain import canon_care, care_plain, context_guard, crisis_care, day_care, emotion, leak_spares, memory, persona, recall_care, story_care  # noqa: E402

SWIFT = REPO / "AmikaCore" / "Sources" / "AmikaCore" / "BrainRules.swift"


def _bridge():
    """The Bridge's modules, loaded by path (its package imports FastAPI settings we do not need here)."""
    import importlib.util

    spec = importlib.util.spec_from_file_location("bridge_sanitize", REPO / "amika-watch-bridge" / "bridge" / "sanitize.py")
    sanitize = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(sanitize)  # type: ignore[union-attr]
    return sanitize


def _constant(path: Path, name: str) -> str:
    """A string constant of a Bridge module, read from its source (the module imports the Bridge's settings)."""
    import ast

    tree = ast.parse(path.read_text(encoding="utf-8"))
    values: dict[str, str] = {}
    for node in tree.body:
        if isinstance(node, ast.Assign) and len(node.targets) == 1 and isinstance(node.targets[0], ast.Name):
            try:
                values[node.targets[0].id] = _eval(node.value, values)
            except ValueError:
                continue
    return values[name]


def _constant_number(path: Path, name: str, keyword: str = "") -> str:
    """A number constant of a Bridge module (`3`, or `timedelta(hours=6)` read by its keyword), from its source."""
    import ast

    for node in ast.parse(path.read_text(encoding="utf-8")).body:
        if isinstance(node, ast.Assign) and len(node.targets) == 1 and getattr(node.targets[0], "id", "") == name:
            value = node.value
            if isinstance(value, ast.Call):
                value = next(k.value for k in value.keywords if k.arg == keyword)
            if isinstance(value, ast.Constant) and isinstance(value.value, int):
                return str(value.value)
    raise ValueError(f"{name}: not a number constant")


def _eval(node, values: dict[str, str]) -> str:
    import ast

    if isinstance(node, ast.Constant) and isinstance(node.value, str):
        return node.value
    if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Add):
        return _eval(node.left, values) + _eval(node.right, values)
    if isinstance(node, ast.Name) and node.id in values:
        return values[node.id]
    raise ValueError("not a string constant")


# ------------------------------------------------------------------------------------------------ writing Swift
def literal(text: str) -> str:
    """A Swift raw string literal that holds `text` as it is."""
    hashes = "#"
    while f'"{hashes}' in text:
        hashes += "#"
    if "\n" in text:
        body = text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
        return f'"{body}"'
    return f'{hashes}"{text}"{hashes}'


def icu(pattern: str) -> str:
    """A Python pattern as ICU reads it the same way."""
    if "(?P" in pattern:
        raise ValueError(f"named group in {pattern!r}: write it without a name")
    return re.sub(r"(?<!\\)((?:\\\\)*)\\Z", r"\1\\z", pattern)


def flags(compiled: re.Pattern) -> str:
    out = []
    if compiled.flags & re.IGNORECASE:
        out.append(".i")
    if compiled.flags & re.DOTALL:
        out.append(".s")
    if compiled.flags & re.MULTILINE:
        out.append(".m")
    return "[" + ", ".join(out) + "]"


def pat(compiled: re.Pattern) -> str:
    return f"PyRe({literal(icu(compiled.pattern))}, {flags(compiled)})"


def strings(items) -> str:
    return "[" + ", ".join(literal(x) for x in items) + "]"


def string_map(mapping: dict) -> str:
    if not mapping:
        return "[:]"
    return "[" + ", ".join(f"{literal(k)}: {literal(v)}" for k, v in mapping.items()) + "]"


def pairs(items) -> str:
    return "[" + ", ".join(f"({literal(a)}, {literal(b)})" for a, b in items) + "]"


def words(items) -> str:
    return "Set(" + strings(sorted(items)) + ")"


def block() -> str:
    sanitize = _bridge()
    bridge = REPO / "amika-watch-bridge" / "bridge"
    lines: list[str] = []

    def let(name: str, value: str, kind: str = "") -> None:
        lines.append(f"    static let {name}{(': ' + kind) if kind else ''} = {value}")

    # persona.py
    let("maxSegments", str(persona.MAX_SEGMENTS))
    let("maxSegmentChars", str(persona.MAX_SEGMENT_CHARS))
    let("noteLead", literal(persona.NOTE_LEAD))
    let("noName", literal(persona.NO_NAME))
    let("bridgeUntrustedRule", literal(persona.BRIDGE_UNTRUSTED_RULE))
    let("bridgeHomePart", literal(persona.BRIDGE_HOME_PART))
    let("leanUntrustedRule", literal(persona.LEAN_UNTRUSTED_RULE))
    let("leanHomePart", literal(persona.LEAN_HOME_PART))
    let("device", pairs(persona._DEVICE.items()), "[(String, String)]")
    let("settled", strings(persona._SETTLED))
    for name in ("_EMOJI", "_STAGE", "_SFX", "_TAG", "_QUOTED", "_THOUGHT", "_STARRED"):
        let("persona" + _camel(name), pat(getattr(persona, name)))
    let("personaOpen", literal(persona._OPEN))
    let("personaClose", literal(persona._CLOSE))
    let("personaNotAnEnd", pat(re.compile(persona.NOT_AN_END)))
    # emotion.py
    let("registers", strings(emotion.REGISTERS))
    let("emotionSets", "[" + ", ".join(f"{literal(k)}: {strings(v)}" for k, v in emotion.EMOTION_SETS.items()) + "]",
        "[String: [String]]")
    let("defaultEmotion", literal(emotion.DEFAULT_EMOTION))
    let("emotionAliases", string_map(emotion._ALIASES), "[String: String]")
    let("emotionNearest", "[" + ", ".join(f"{literal(k)}: {string_map(v)}" for k, v in emotion._NEAREST.items()) + "]",
        "[String: [String: String]]")
    # context_guard.py
    let("guardWithheld", literal(context_guard.WITHHELD))
    let("guardEventWithheld", literal(context_guard.EVENT_WITHHELD))
    let("guardField", pat(context_guard._FIELD))
    let("guardPatterns", "[" + ", ".join(pat(p) for p in context_guard._PATTERNS) + "]", "[PyRe]")
    let("guardSpaced", pat(context_guard._SPACED))
    let("guardJoined", pat(context_guard._JOINED))
    # crisis_care.py
    let("crisisMark", literal(crisis_care.MARK))
    let("crisisStaySegment", f"({literal(crisis_care.STAY.text)}, {literal(crisis_care.STAY.tone)})")
    let("crisisHelpSegment", f"({literal(crisis_care.HELP.text)}, {literal(crisis_care.HELP.tone)})")
    let("crisisLocalEmergency", literal(crisis_care.LOCAL_EMERGENCY))
    let("careUrgent", strings(crisis_care.URGENT))
    let("crisisMaxSegments", str(crisis_care.MAX_SEGMENTS))
    for name in ("_SENTENCE", "_SMALL", "_STAYS", "_HELP", "_SORRY", "_TAKES_BACK", "_NIGHT", "_MORNING", "_WANTS_HELP", "_GOOD_NEWS", "_NOT_ONLY_GOOD", "_THAT_NIGHT"):
        let("crisis" + _camel(name), pat(getattr(crisis_care, name)))
    let("careLines", strings(crisis_care.LINES))  # persona/care_lines.txt
    let("careStaying", strings(crisis_care.STAYING))
    for name in ("SORRY", "TAKEN_BACK", "NIGHT", "MORNING", "NOT_NOW", "LATER", "HERE", "GLAD", "ASK"):
        line = getattr(crisis_care, name)
        let("care" + _camel("_" + name), f"({literal(line.text)}, {literal(line.tone)})")
    let("careGentle", pairs((x.text, x.tone) for x in crisis_care.GENTLE), "[(String, String)]")
    let("careAfterNote", literal(crisis_care.AFTER_NOTE))
    let("crisisTones", strings(crisis_care.TONES))
    # leak_spares.py: PromptLeak.swift's alone, on turns nothing has flagged
    let("leakSparesStay", pat(leak_spares.LEAK_SPARES_STAY))
    let("leakSparesHelp", pat(leak_spares.LEAK_SPARES_HELP))
    # care_plain.py
    for name in ("_TIME", "_DATE", "_WEATHER", "_CALENDAR", "_NAMED", "_SUM", "_HEAVY", "_ASKS", "_POLITE", "_ABOUT_US", "_LINE", "_ISO",
                 "_CLOCK_24", "_SAID", "_QUOTED", "_OUTSIDE", "_WORD"):
        let("plain" + _camel(name), pat(getattr(care_plain, name)))
    let("plainNothing", literal(care_plain.NOTHING))
    let("plainSmall", words(care_plain._SMALL))
    let("plainKinds", words(care_plain._KINDS))
    let("plainMonths", strings(care_plain.MONTHS))
    # memory.py (stems)
    let("memoryStop", words(memory._STOP))
    let("memoryIrregular", string_map(memory._IRREGULAR), "[String: String]")
    let("memorySynonyms", strings(memory._SYNONYMS))
    # recall_care.py
    let("recallFallback", pairs((x.text, x.tone) for x in recall_care.FALLBACK), "[(String, String)]")
    for name in ("_ASKS", "_PARTICULAR", "_LIFE", "_COUNT", "_SPOKEN_Q", "_SPOKEN", "_CLAUSE", "_LEAD", "_GUESS", "_POINTS", "_NOT_KNOWN", "_CLAIM", "_ASK_BACK", "_TOKEN", "_VALUE_TOKEN", "_DIGIT", "_DIGITS", "_OPENER", "_EMBEDDED_VERB", "_FAVOURITE", "_MEASURE", "_CAPITAL_RUN", "_HIS", "_SAW", "_SEE", "_WORD", "_CAPITAL",
                 "_FULL_NAME", "_NAME_SENTENCE", "_PERSON", "_SENTENCE", "_CONFIRM", "_RUN_BREAK",
                 "_COMMA_CLAUSE", "_COMMA_HEDGE", "_K_DIGITS", "_DECIMAL", "_K_WORDS", "_SCALE_COMMA",

                 "_W_OPEN", "_W_NEVER", "_W_VERB", "_W_FIRST", "_C_FRAME", "_C_NOT_FRAGMENT", "_C_WORD", "_C_FILL",
                 "_C_VALUE", "_C_COPULA", "_C_HEDGED", "_C_THIRD", "_C_YESNO", "_C_DASH", "_C_GREETING",
                 "_S_SHAPE", "_S_KIND", "_S_FIRST", "_S_END", "_V_OWN", "_V_THING", "_V_SUBJECT", "_BACK", "_V_THERE", "_TOTAL", "_DATE_ASK"):
        let("recall" + _camel(name), pat(getattr(recall_care, name)))
    let("recallStop", words(recall_care._STOP))
    let("recallGroups", strings(recall_care._GROUPS))
    let("recallTenses", string_map(recall_care._TENSES), "[String: String]")
    let("recallPhrases", "[" + ", ".join(f"({pat(p)}, {literal(w)})" for p, w in recall_care._PHRASES) + "]",
        "[(PyRe, String)]")
    let("recallAlways", words(recall_care._ALWAYS))
    let("recallMonths", strings(recall_care._MONTHS))
    let("recallDDate", pat(recall_care._D_DATE))
    let("recallFunction", words(recall_care._FUNCTION))
    let("recallTitle", words(recall_care._TITLE))
    let("recallImperative", words(recall_care._IMPERATIVE))
    let("recallIndefinite", words(recall_care._INDEFINITE))
    let("recallWParts", "[" + ", ".join(pat(p) for p in recall_care._W_PARTS) + "]", "[PyRe]")
    let("recallHonestWords", strings(recall_care._HONEST_WORDS.split()))
    let("recallNumberWord", "[" + ", ".join(f"{literal(k)}: {v}" for k, v in recall_care._NUMBER_WORD.items()) + "]",
        "[String: Int]")
    let("recallTens", words(recall_care._TENS))
    let("recallTime", str(recall_care.TIME))
    let("recallHour", "[" + ", ".join(f"{literal(k)}: {v}" for k, v in recall_care._HOUR.items()) + "]", "[String: Int]")
    let("recallTimeRe", pat(recall_care._TIME))
    let("recallYearShort", pat(recall_care._YEAR_SHORT))
    let("recallPeople", pat(recall_care._PEOPLE))
    # round 44: what tells him a fact of his life on an unheld turn, and a name given as his after a held answer
    let("recallTShapes", "[" + ", ".join(pat(p) for p in recall_care._T_SHAPES) + "]", "[PyRe]")
    for name in ("_T_GUESS", "_T_NOT", "_T_ASKS", "_T_FROM_WHAT", "_T_HOPE", "_T_OR", "_T_WHICH", "_T_HELP", "_P_OWN", "_P_WH", "_P_CUE", "_P_VERB", "_P_ALONE", "_P_NOT", "_P_RHET", "_P_QUICK", "_P_CLAUSE", "_T_NOT_FRAGMENT", "_HIS_NAME",
                 "_K_TIME", "_K_CODE", "_K_NUMBER", "_K_WEEKDAY", "_K_MONTH", "_K_DIGIT_TOKEN", "_K_ORDINAL"):
        let("recall" + "".join(w.title() for w in name.strip("_").split("_")), pat(getattr(recall_care, name)))
    let("recallScales", words(recall_care._SCALES))
    let("recallNotAlone", words(recall_care._NOT_ALONE))
    let("recallShort", words(f"{a}:{b}" for a, b in recall_care._SHORT))
    let("recallOrdinary", words(recall_care._ORDINARY))
    let("recallEmbedded", "[" + ", ".join(f"({pat(p)}, {literal(t)})" for p, t in recall_care._EMBEDDED) + "]",
        "[(PyRe, String)]")
    # story_care.py
    let("storyNotHis", f"({literal(story_care.NOT_HIS.text)}, {literal(story_care.NOT_HIS.tone)})")
    let("storySections", strings(story_care.STORY_SECTIONS))
    let("storyWords", strings(story_care.STORY_WORDS.values()))
    for name in ("_SENTENCE", "_HERS", "_HIS", "_ASKED", "_LIFE", "_GUESSING", "_ABOUT_HER", "_INBOX"):
        let("story" + _camel(name), pat(getattr(story_care, name)))
    # canon_care.py
    for name in ("_SENTENCE", "_LEAD", "_HERS", "_HIS", "_SAME", "_AGE_WORD"):
        let("canon" + _camel(name), pat(getattr(canon_care, name)))
    let("canonNumbers", strings(canon_care._NUMBERS))
    let("canonTens", "[" + ", ".join(f"{literal(k)}: {v}" for k, v in canon_care._TENS.items()) + "]", "[String: Int]")
    let("canonMonths", strings(canon_care._MONTHS))
    let("canonAsks", "[" + ", ".join(f"({literal(k)}, {pat(p)})" for k, p in canon_care.ASKS.items()) + "]",
        "[(String, PyRe)]")
    # day_care.py
    for name in ("_SENTENCE", "_HERS", "_HIS", "_ASIDE", "_ABOUT_HIM", "_ASKS_HIM", "_OFFER", "_WORD", "_READY", "_BREWING", "_PLACEHOLDER"):
        let("day" + _camel(name), pat(getattr(day_care, name)))
    let("dayDrinks", words(day_care._DRINKS))
    let("dayFiller", words(day_care._FILLER))
    let("dayCommon", words(day_care._COMMON))
    let("dayCare", words(day_care._CARE))
    # the Bridge: its notes in her context, the UNTRUSTED rule and what stands in for withheld text, her moments' notes
    let("bridgeMedicalNote", literal(_constant(bridge / "openamika.py", "MEDICAL_NOTE")))
    let("bridgeCrisisNote", literal(_constant(bridge / "openamika.py", "CRISIS_NOTE")))
    let("sanitizeUntrustedRule", literal(sanitize.UNTRUSTED_RULE))
    let("sanitizeWithheld", literal(sanitize.WITHHELD))
    let("sanitizeEventWithheld", literal(sanitize.EVENT_WITHHELD))
    # sanitize.py's nets for outside text (D-59 a, trust-care): its folding tables and its phrase lists
    let("sanitizeInstructions", "[" + ", ".join(pat(p) for p in sanitize._INSTRUCTION_PATTERNS) + "]")
    let("sanitizeJoined", "[" + ", ".join(pat(p) for p in sanitize._JOINED_PATTERNS) + "]")
    let("sanitizeOrders", "[" + ", ".join(pat(p) for p in sanitize._ORDER_PATTERNS) + "]")
    let("sanitizeConfusables", string_map({chr(k): v for k, v in sanitize._CONFUSABLES.items()}), "[String: String]")
    let("sanitizeDigitsI", string_map({chr(k): chr(v) for k, v in sanitize._DIGITS_I.items()}), "[String: String]")
    let("sanitizeDigitsL", string_map({chr(k): chr(v) for k, v in sanitize._DIGITS_L.items()}), "[String: String]")
    let("sanitizeMarkers", pat(sanitize._MARKERS))
    let("sanitizeLineBreakHyphen", pat(sanitize._LINE_BREAK_HYPHEN))
    let("sanitizeSpaced", pat(sanitize._SPACED))
    let("homeContextPart", literal(_constant(bridge / "home.py", "CONTEXT_PART")))
    let("calendarMaxEvents", _constant_number(bridge / "calendar_context.py", "MAX_EVENTS"))
    let("calendarMaxAgeHours", _constant_number(bridge / "calendar_context.py", "MAX_AGE", "hours"))
    let("calendarHorizonHours", _constant_number(bridge / "calendar_context.py", "HORIZON", "hours"))
    let("followUpAsk", literal(_constant(bridge / "moments.py", "FOLLOW_UP_ASK")))
    let("morningNote", literal(_constant(bridge / "moments.py", "MORNING_NOTE")))
    let("briefNote", literal(_constant(bridge / "moments.py", "BRIEF_NOTE")))
    let("aheadNote", literal(_constant(bridge / "moments.py", "AHEAD_NOTE")))
    return "\n".join(lines) + "\n"


def _camel(name: str) -> str:
    return "".join(part.capitalize() for part in name.strip("_").lower().split("_"))


HEADER = '''import Foundation

// GENERATED by amika-brain/tools/gen_brain_swift.py from amika-brain's persona.py, emotion.py, context_guard.py,
// crisis_care.py, memory.py, recall_care.py, story_care.py, canon_care.py, day_care.py and the Bridge's openamika.py,
// sanitize.py and moments.py. Do not edit: change the Python and run the script (amika-brain/tests/test_brain_swift.py
// fails while this file is behind). docs/briefs/phone-turn.md.

// swiftlint:disable line_length
enum BrainRules {
'''


def render() -> str:
    return HEADER + block() + "}\n"


def main(argv: list[str]) -> int:
    text = render()
    if "--check" in argv:
        if SWIFT.read_text(encoding="utf-8") != text:
            print(f"{SWIFT.name} is behind: run python amika-brain/tools/gen_brain_swift.py")
            return 1
        print(f"{SWIFT.name} is current")
        return 0
    SWIFT.write_text(text, encoding="utf-8")
    print(f"wrote {SWIFT.relative_to(REPO)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
