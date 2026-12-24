"""ask-right step 5 (b): every guard of steps 4 and 5 is shown to bite.

Each row switches one guard off in the source, runs the hands' suites, and restores the file. A guard bites when at
least one test fails with it off. Prints a table and exits 1 if any guard does not bite (or a row no longer applies).

    python3 evals/ask_right/mutate.py [name ...]        (needs swift on PATH; about 3 minutes a row)
"""
import os, re, subprocess, sys
ROOT = os.environ.get("MUTATE_ROOT") or os.path.dirname(os.path.abspath(__file__)) + "/../../AmikaCore/"  # MUTATE_ROOT: a copy of AmikaCore/ to mutate instead
SRC = "Sources/AmikaCore/"
FILTER = "Hands|Slot|Compose"
# name, file, the guard as written, the guard switched off
ROWS = [
    ("form order vetted as the plain order", "Hands.swift",
     "if read.text != SpokenForms.canon(text), HandsVet.flagged(read.text,", "if false, HandsVet.flagged(read.text,"),
    ("carried words vetted alone (hands)", "Hands.swift",
     "if HandsSaidVet.flagged(text, screen: screen) { return nil }", "if false, HandsSaidVet.flagged(text, screen: screen) { return nil }"),
    ("carried words to the full screen", "HandsFullScreen.swift",
     "for words in HandsSaidVet.readings(HandsSaidVet.words(said ?? heard), short: false) {", "for words in [String]() {"),
    ("rules first", "Hands.swift", "if let found = ruled(plain) {", "if false, let found = ruled(plain) {"),
    ("a form's order must be one the rules read", "Hands.swift",
     "reads.first { ruled($0.order) != nil }", "reads.first { ruled($0.order) != nil || true }"),
    ("wordless reminder only is replaced", "Hands.swift",
     "$0.text == HandsReminder.defaultText && abs(", "abs("),
    ("longest turn a form reads", "HandsSaidMore.swift", "guard text.count <= longest else", "guard text.count <= 1_000_000 else"),
    ("tell needs an ask", "HandsSaidMore.swift", "static let asked = String(ask.dropLast())", "static let asked = ask"),
    ("music mood is a known one", "HandsSaidMore.swift",
     'static let mood = "(" + HandsMusic.moodAlternatives + ")"', r'static let mood = #"([a-z]+)"#'),
    ("an add form needs a when", "HandsSaidMore.swift", None, 'static let hasWhen = ""'),
    ("weather forms take no ask lead", "HandsSaidMore.swift", None, "static let plainLead = lead"),
    ("a clock has am or pm", "HandsSaidMore.swift",
     r'static let clockNC = #"\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.)"#', r'static let clockNC = #"\d{1,2}(?::\d{2})?(?:\s*(?:am|pm|a\.m\.|p\.m\.))?"#'),
    ("a wish for a reminder needs its when", "HandsSaidMore.swift",
     'Form(pattern: lead + remindWish + #":?\\s+("# + remindWhen + #"\\s+(?:to|about|that)\\s+.+?)"# + end',
     'Form(pattern: lead + remindWish + #":?\\s+((?:"# + remindWhen + #"\\s+)?(?:to|about|that)\\s+.+?)"# + end'),
    ("the polite end is no message", "HandsCompose.swift", "let parts = nameThenWords(name), politeOnly.matches(parts.body) {", "let parts = nameThenWords(name), false, politeOnly.matches(parts.body) {"),
    ("timer name: exactly one leftover word", "HandsSaidTimes.swift",
     "guard left.count == 1, let name = left.first, name.count >= 3", "guard left.count >= 1, let name = left.first, name.count >= 3"),
    ("timer name: three letters or more", "HandsSaidTimes.swift",
     "guard left.count == 1, let name = left.first, name.count >= 3", "guard left.count == 1, let name = left.first, name.count >= 1"),
    ("the day named is the day booked", "HandsSaidTimes.swift", "if weekday(reply) == day { return reply }", "if weekday(reply) != nil { return reply }"),
    ("a weekday as a name is no day", "HandsSaidTimes.swift", 's = asName.sub(" ", s)', "s = s + \"\""),
    ("alarm retry only with one number", "HandsSaidTimes.swift",
     '.count == 1, let m = HandsPattern(#"\\b(\\d{1,2}', '.count >= 1, let m = HandsPattern(#"\\b(\\d{1,2}'),
    ("words kept as said: day not swapped into them", "HandsSaidTimes.swift",
     "kept.lowercased().contains($0) && !before.contains($0) } ? text : swapped", "kept.lowercased().contains($0) && !before.contains($0) } ? swapped : swapped"),
    ("a next turn goes on a reminder only as to/about", "HandsSlot.swift", "follow?.wordless, Self.goesOn.matches(said) {", "follow?.wordless {"),
    ("a thing joined by to is kept, order words or not", "HandsSaidTimes.swift",
     'for join in ["to", "about", "that", "of"] where low.contains', "for join in [String]() where low.contains"),
    ("order-only words are no thing", "HandsSaidTimes.swift",
     "guard !words.isEmpty, words.allSatisfy(orderOnly.contains) else { return what }", "guard words.isEmpty else { return what }"),
    ("a bare text-someone with a question mark is a question", "HandsSaidMore.swift",
     'Form(pattern: lead + asked + #"(?:text|txt|message|msg)\\s+"# + person + end, order: "text $1"),',
     'Form(pattern: lead + ask + #"(?:text|txt|message|msg)\\s+"# + person + end, order: "text $1"),'),
    ("a message with no words asks, opens nothing", "HandsCompose.swift",
     "if order.kind == .message, order.body == nil { return HandsReply(text: askWords(order.to)) }",
     "if false, order.kind == .message, order.body == nil { return HandsReply(text: askWords(order.to)) }"),
    ("never mind is no message", "HandsCompose.swift",
     "guard !flat.isEmpty, flat.count <= maxBody, !noWords.matches(flat) else { return nil }", "guard !flat.isEmpty, flat.count <= maxBody else { return nil }"),
    ("only a relation is followed by a name", "HandsCompose.swift", "relations.contains(words[1].lowercased()), ", ""),
    ("her line says to only when they said to", "HandsSaidTimes.swift",
     'if low.contains(" to \\(thing.lowercased())") || low.hasPrefix("to \\(thing.lowercased())") { return line }', "if true { return line }"),
    ("a bare hour in the night is asked about", "Hands.swift",
     "made = HandsSaidTimes.whichHalf(made, said: text, clock: clock)", "_ = HandsSaidTimes.whichHalf(made, said: text, clock: clock)"),
    ("a half said anywhere is no bare hour", "HandsSaidTimes.swift", "guard !halfSaid.matches(low), let m = bareAt.search(low)", "guard let m = bareAt.search(low)"),
    ("the half's own hour must be the hour asked about", "HandsSaidTimes.swift", "n != bare.hour { return nil }", "n != bare.hour, false { return nil }"),
    ("two lengths are never summed", "Hands.swift", "if HandsSaidFix.lengths(text) != nil {", "if false, HandsSaidFix.lengths(text) != nil {"),
    ("one length in parts is one timer", "HandsSaidTimes.swift", "contains(where: { $1 >= $0 })", "contains(where: { _, _ in true })"),
    ("two timers only after order words", "HandsSaidTimes.swift", "guard first.ok else { return nil }", ""),
    ("a follow-on add's verb is no part of the thing", "HandsSlot.swift",
     'if w.count > 1, ["add", "put", "get"].contains(w[0]) { w.removeFirst(); more = true }', ""),
    # step 6: questions about something she did
    ("a question about a done thing is no order", "Hands.swift",
     "if let ask = HandsDid.asked(text) { return HandsDid.intent(ask.about) }", ""),
    ("a question is answered from the record", "Hands.swift",
     "if among == nil, !careEpisode, let ask = HandsDid.asked(asked) {", "if false, among == nil, !careEpisode, let ask = HandsDid.asked(asked) {"),
    ("the same alarm or timer asked twice is one", "HandsDid.swift",
     "!another.matches(said) else { return reply }", "!another.matches(said), false else { return reply }"),
    ("another says they want two", "HandsDid.swift",
     "!another.matches(said) else { return reply }", "true else { return reply }"),
    ("a timer is the same only inside two minutes", "HandsDid.swift", "<= sameTimerFor", "<= 86_400"),
    ("only the first alarm says where it lives", "Hands.swift", "!ledger.toldAlarmHome, let r = made", "let r = made"),
    ("a where question never goes to the Mac", "BrainChoice.swift",
     "guard [.calendarAdd, .weather, .music, .compose].contains(intent) else { return nil }",
     "guard [.calendarAdd, .weather, .music, .compose].contains(intent) || intent == .listAlarms else { return nil }"),
    ("it needs the turn before", "HandsDid.swift", "case .it: nil", "case .it: .listAlarms"),
    ("an order in the turn is still an order", "HandsDid.swift",
     'if orderOpeners.contains(opens.first ?? "") { return nil }', ""),
    ("the offer is booked only on a whole yes", "HandsAfter.swift",
     "if whole(Self.addYesWords + Self.offerYesWords, leads: Self.yesLeads) { return .offered(offer) }", "if true { return .offered(offer) }"),
    ("the time asked about must be the time on record", "HandsDid.swift",
     "matched = pending.filter { abs($0.fireAt - b.fireAt) < 60 }", "matched = pending"),
    ("about it, only a question's own tail may follow", "HandsDid.swift",
     "if about == .it, !w[(i + 1)...].allSatisfy({ tails.contains($0) || $0.first?.isNumber == true }) { return nil }", ""),
    ("make sure you set is an order", "HandsDid.swift",
     'guard lead != ["make", "sure"], rest.count > 1 else { return nil }', "guard rest.count > 1 else { return nil }"),
    ("set off is no making", "HandsDid.swift", '["off", "out", "aside", "down"].contains(w[i + 1])', "false"),
    ("I'm is no second name", "HandsCompose.swift",
     "func theirs(_ w: String) -> Bool { [", "func theirs(_ w: String) -> Bool { false && ["),
]


def run(name, file, old, new):
    path = ROOT + SRC + file
    src = open(path).read()
    if old is None:  # a whole definition line, found by its name
        head = new.split("=")[0]
        lines = [l for l in src.split("\n") if l.strip().startswith(head.strip())]
        if len(lines) != 1:
            return "no longer applies"
        old, new = lines[0], re.match(r"\s*", lines[0]).group(0) + new
    if src.count(old) != 1:
        return "no longer applies"
    open(path, "w").write(src.replace(old, new))
    try:
        out = subprocess.run(["swift", "test", "--filter", FILTER], cwd=ROOT, capture_output=True, text=True)
    finally:
        open(path, "w").write(src)
    text = out.stdout + out.stderr
    if "error:" in text and "Test run with" not in text:
        return "did not build"
    failed = sorted(set(re.findall(r"✘ Test (\w+)\(", text)))
    return f"bites: {len(failed)} tests fail ({', '.join(failed[:3])})" if failed else "DOES NOT BITE"


if __name__ == "__main__":
    only = sys.argv[1:]
    bad = 0
    for row in ROWS:
        if only and not any(o in row[0] for o in only):
            continue
        got = run(*row)
        bad += not got.startswith("bites")
        print(f"| {row[0]} | {row[1]} | {got} |", flush=True)
    sys.exit(1 if bad else 0)
