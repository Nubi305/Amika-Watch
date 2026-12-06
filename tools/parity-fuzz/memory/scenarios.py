scenario([
 ["turn", "t1", "My name is Sam. I work at Harbor Books. My boss there is Priya.", T0],
 ["turn", "t2", "My sister Nora has a baby boy called Leo. I'm allergic to peanuts.", T0 + 60],
 ["turn", "t3", "I've got a job interview at Halden on Friday.", T0 + 120],
 ["recall", "Hey Amika!", T0 + 180],
 ["turn", "t4", "Halden moved my interview to Monday.", T0 + DAY],
 ["turn", "t5", "I quit Harbor Books.", T0 + DAY + 60],
 ["inferred", ["He works at Harbor Books.", "His boss is Priya.", "He has an interview on 2026-11-23.", "He likes Tokyo.", "short"], "I work at Harbor Books. My boss there is Priya. Interview Monday.", T0 + DAY + 120],
 ["recall", "What should I eat for dinner?", T0 + DAY + 200, 0],
 ["recall", "how is my sister and her kid", T0 + 2 * DAY, 0],
 ["recall", "Morning!", T0 + 6 * DAY, 0],
 ["turn", "t6", "The interview went well, I think.", T0 + 6 * DAY + 60],
 ["turn", "t7", "Forget that.", T0 + 6 * DAY + 120],
 ["recall", "(follow-up check)", T0 + 7 * DAY, 0],
], "basic")
scenario([
 ["turn", "u2", "\u2600\ufe0f Good morning! My mum's been ill.", T0 + 120],
 ["recall", "\u2600\ufe0f Good morning!", T0 + DAY + 100, 0],
 ["turn", "u3", "Party on Feb 29 with Nora", T0 + 200],
], "edges")
# "Forget that" after a move, a cancel, a new job and a change of home (reviewer 11-2 and scope C): nothing of the
# forgotten words left, the old job, boss and home back, a newer job kept, a second "Forget that" a no-op.
for name, said in [
    ("forget_move", ["I have an interview at the cannery on Friday.", "Actually the interview at the cannery is on Monday now. My sister had a baby girl named Ivy.", "Forget that."]),
    ("forget_cancel", ["I have an interview at the cannery on Friday.", "I'm not going to the interview at the cannery anymore.", "Forget that."]),
    ("forget_job", ["I work at Harbor Books. My boss there is Priya.", "I'm starting at Halden next Monday. My first day is going to be scary.", "Forget that.", "Forget that."]),
    ("forget_newer_job", ["I work at Harbor Books. My boss there is Priya.", "I'm starting at Halden next Monday. My first day is going to be scary.", "I'm starting at Marlow Foods on Friday.", "Forget that."]),
    ("forget_home", ["I live in Leeds.", "I've moved to Porto, the movers come back on Friday. The flat is tiny.", "Forget that."]),
    ("forget_beside", ["I moved to Leeds. My mum's been ill.", "Forget that."]),
    ("forget_job_twice", ["I work at Harbor Books. My boss there is Priya.", "I'm starting at Halden next Monday. My first day is going to be scary.", "I'm starting at Halden next Monday.", "Forget that."]),
    ("forget_joined_place", ["I live in York.", "I've moved to Brighton and Hove and the movers come back on Friday. The flat is tiny.", "Forget that."]),
    ("places_joined", ["I moved to Stow on the Wold last week.", "I'm starting at Marks and Spencer next Monday.", "I live in Trinidad and Tobago.", "I moved to Leeds and I love it.", "I live in Leeds and"]),
    ("i_am_each_way", ["I’m from York.", "i 'm starting at Halden next Monday.", "My name’s Sam.", "I’ve moved to Leeds.", "I am seeing Nora tonight.", "I’m so nervous about tomorrow."]),
]:
    scenario([["turn", "%s%d" % (name, i), text, T0 + i * DAY / 4] for i, text in enumerate(said)], name)
# a fact that shares exactly half of what the message could match (float summing order)
ops = []
k = 0
for i in range(20):
    ws = []
    if i < 15: ws += ["alpha", "bravo"] if i % 2 == 0 else ["charlie", "delta"]
    if i < 15 and i >= 1: ws += [["alpha", "bravo"], ["charlie", "delta"]][(i + 1) % 2] if i >= 2 else []
    ops.append(["turn", "h%d" % i, "The %s widget%d gadget%d thing." % (" ".join(ws), i, i), T0 + i])
ops.append(["recall", "alpha bravo charlie delta", T0 + 100, 0])
scenario(ops, "half")
# random talk
KNOWN = ["5000000", "9999999999", "zoe\u0308", "\u03a3", "\U0001fae9", "e\u0301", "\ufe0f", "\u200d", "\ue000", "hopele\u00df"]
pool = [t for t in texts if 8 < len(t) < 120 and not any(k in t for k in KNOWN)]
r2 = random.Random(11)
for s in range(400):
    ops = []; at = T0
    for i in range(r2.randint(6, 30)):
        at += r2.choice([30.0, 600.0, 7200.0, DAY, 2 * DAY])
        x = r2.random()
        if x < 0.6: ops.append(["turn", "r%d" % i, " ".join(r2.sample(pool, r2.randint(1, 3))), at])
        elif x < 0.75:
            said = " ".join(r2.sample(pool, 2)); ops.append(["inferred", r2.sample(pool, r2.randint(1, 4)), said, at])
        else: ops.append(["recall", r2.choice(pool), at, r2.choice([0, 2, 12])])
    scenario(ops, "rand%d" % s)
# many facts sharing few words: recall ranking, sums of several weights
voc = "dog cat mum dad sister brother work job boss surgery hospital doctor run race marathon football gym birthday party film music garden holiday school exam study flat house car food dinner cook".split()
for s in range(150):
    ops = []; at = T0
    for i in range(r2.randint(10, 60)):
        at += r2.choice([1.0, 30.0, 3600.0])
        ops.append(["turn", "v%d" % i, "The " + " ".join(r2.sample(voc, r2.randint(2, 6))) + " plan%d." % r2.randint(0, 9), at])
    for j in range(6):
        ops.append(["recall", " ".join(r2.sample(voc, r2.randint(1, 6))), at + 100 + j, r2.choice([0, 3])])
    scenario(ops, "voc%d" % s)
