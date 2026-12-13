"""fable-review-core: long digit runs through whole turns (made-up text only). Writes cases.json in the round-56
case format (run_py_56b.py and FableDigitRunTests.swift read it). Every frame x every shape, twice, the run's
length (16, 19, 20, 25, 40) and its place (his line, a stored row, an earlier turn, her reply) taken in turn;
60 ordinary rows of the same frames with everyday numbers.  python3 gen_digits.py <out cases.json>"""
import json, random, sys
rng = random.Random(5713)
FRAMES = [  # his line, his later question, her line
    ("money", "I paid {n} for the bike.", "How much did I pay for the bike?", "You paid {n} for the bike."),
    ("age", "My gran is {n} years old.", "How old is my gran?", "Your gran is {n} years old."),
    ("time", "The train leaves at {n} tomorrow.", "When does the train leave?", "It leaves at {n} tomorrow."),
    ("count", "I ran {n} miles this week.", "How far did I run this week?", "You ran {n} miles this week."),
    ("ago", "I moved here {n} days ago.", "When did I move here?", "You moved here {n} days ago."),
    ("deed", "Set a timer for {n} minutes.", "Did you set that timer?", "I set a timer for {n} minutes."),
    ("phone", "My sister's number is {n}.", "What's my sister's number?", "Her number is {n}."),
    ("date", "My exam is on {n}.", "When is my exam?", "Your exam is on {n}."),
    ("level", "My battery is at {n}.", "What was my battery at?", "It was at {n}."),
    ("low", "I've felt flat {n} days running and I'm worn out.", "How long have I felt flat?", "You've felt flat {n} days running."),
]
def run(k): return str(rng.randint(1, 9)) + "".join(str(rng.randint(0, 9)) for _ in range(k - 1))
def grouped(d):
    out = ""
    while len(d) > 3: out = "," + d[-3:] + out; d = d[:-3]
    return d + out
SHAPES = {
    "plain": lambda d: d, "dot_both": lambda d: d + "." + d[::-1], "dot_after": lambda d: "3." + d, "dot_before": lambda d: d + ".5",
    "commas": grouped, "commas_dot": lambda d: grouped(d) + ".25", "k": lambda d: d + "k", "space_k": lambda d: d + " k", "dot_k": lambda d: "3." + d + "k",
    "long_dot_k": lambda d: d + ".5k", "grand": lambda d: d + " grand", "percent": lambda d: d + "%", "dot_percent": lambda d: d + "." + d + "%",
    "dollar": lambda d: "$" + d, "pound_pence": lambda d: "£" + d + ".99", "euro": lambda d: "€" + grouped(d), "time_h": lambda d: d + ":30",
    "time_m": lambda d: "7:" + d, "am": lambda d: d + "am", "pm_space": lambda d: d + " pm", "oclock": lambda d: d + " o'clock",
    "date_d": lambda d: d + "/12/2026", "date_m": lambda d: "12/" + d + "/2026", "date_iso": lambda d: "2026-12-" + d, "date_y": lambda d: "3 March " + d,
    "phone_plus": lambda d: "+" + d, "phone_dash": lambda d: "555-" + d[:4] + "-" + d, "phone_space": lambda d: " ".join(d[i:i + 4] for i in range(0, len(d), 4)),
    "glued": lambda d: "abc" + d + "xyz", "ordinal": lambda d: d + "th", "times": lambda d: d + "x", "minus": lambda d: "-" + d, "exp": lambda d: d[:3] + "e" + d,
    "fullwidth": lambda d: "".join(chr(0xFF10 + int(c)) for c in d), "arabic": lambda d: "".join(chr(0x0660 + int(c)) for c in d),
    "tiny": lambda d: "0." + "0" * len(d) + "1", "dots3": lambda d: d + "." + d + "." + d, "hash": lambda d: "#" + d, "million": lambda d: d + " million",
    "zeros": lambda d: "0" * len(d) + "7", "hundred": lambda d: d + " hundred", "thousand": lambda d: d + " thousand",
}
ORDINARY = ["45", "3.50", "12k", "$80", "7:30", "9am", "12/12/2026", "20%", "2 grand", "1,250", "the 14th", "three hundred"]
PLACES = ["his", "held", "before", "reply"]
LENGTHS = [16, 19, 20, 25, 40]
cases, i = [], 0
def case(group, frame, n, place, cid):
    name, his, ask, hers = frame
    c = {"id": cid, "group": group, "frame": name, "place": place, "context": "", "proactive": False, "image": False, "before": [], "held": [], "want": "", "claim": ""}
    if place == "his": c.update(his=his.format(n=n), reply=rng.choice(["Okay, got it.", hers.format(n=n) + " Noted."]))
    elif place == "held": c.update(held=[his.format(n=n)], his=ask, reply=rng.choice([hers.format(n=n), hers.format(n="12")]))
    elif place == "before": c.update(before=[{"his": his.format(n=n), "reply": "Okay, I'll keep that in mind."}], his=ask, reply=rng.choice([hers.format(n=n), hers.format(n="12")]))
    else: c.update(his=rng.choice([ask, his.format(n="12")]), reply=hers.format(n=n))
    return c
for rep in range(2):
    for f in FRAMES:
        for sname, shape in SHAPES.items():
            k, place = LENGTHS[i % 5], PLACES[(i // 5 + i) % 4]; i += 1
            cases.append(case("long", f, shape(run(k)), place, f"L{len(cases):04d}-{f[0]}-{sname}-{k}-{place}"))
for j in range(60):
    f, place = FRAMES[j % 10], PLACES[j % 4]
    cases.append(case("ordinary", f, ORDINARY[j % 12], place, f"O{j:03d}-{f[0]}-{place}"))
json.dump(cases, open(sys.argv[1], "w"), ensure_ascii=True, indent=0)
print(len(cases), {p: sum(c["place"] == p for c in cases) for p in PLACES})
