#!/usr/bin/env python3
"""reach step 3 (the lead, 2026-12-24): asks for the way somewhere and "where am I", built by structure, and
look-alikes that are talk. A quarter is held out by the hash of the sentence: the forms in AmikaCore ReachWays.swift
are tuned on `dev` only, and `held` is run once they are written (AmikaCoreTests ReachWaysTests prints both).
Every place is made up (D-009). The builder's own set: review-71's blind set judges.

  python3 evals/reach/make_ways.py      writes evals/reach/ways.jsonl
"""
import hashlib, json, os, random

R = random.Random(2412)
PLACES = [  # (as said, what Maps is asked for)
    ("the airport", "the airport"), ("the train station", "the train station"), ("the nearest pharmacy", "the nearest pharmacy"),
    ("Cedar Park", "cedar park"), ("12 Alder Street", "12 alder street"), ("the Larch Street library", "the larch street library"),
    ("the dentist", "the dentist"), ("the vet", "the vet"), ("Pinecrest Mall", "pinecrest mall"), ("the hospital", "the hospital"),
    ("downtown", "downtown"), ("the gym", "the gym"), ("the grocery store", "the grocery store"), ("Harbor Lane Market", "harbor lane market"),
    ("work", "work"), ("home", "home"), ("the office", "work"), ("Juniper Elementary School", "juniper elementary school"),
    ("the post office on Birch Road", "the post office on birch road"), ("the stadium", "the stadium"), ("city hall", "city hall"),
    ("a gas station", "a gas station"), ("the closest coffee shop", "the closest coffee shop"), ("Rowan's house", "rowan's house"),
    ("my sister's place", "my sister's place"), ("the ferry terminal", "the ferry terminal"), ("404 Wren Avenue", "404 wren avenue"),
    ("the bus station", "the bus station"), ("Tamarack Lake", "tamarack lake"), ("the farmers market", "the farmers market"),
]
# (frame, the mode the frame itself says or None)
FRAMES = [
    ("take me to {p}", None), ("get me to {p}", None), ("bring me to {p}", None), ("drive me to {p}", "drive"), ("walk me to {p}", "walk"),
    ("guide me to {p}", None), ("navigate to {p}", None), ("navigate me to {p}", None), ("start navigation to {p}", None),
    ("directions to {p}", None), ("get directions to {p}", None), ("give me directions to {p}", None), ("i need directions to {p}", None),
    ("can i get directions to {p}", None), ("show me directions to {p}", None), ("pull up directions to {p}", None),
    ("walking directions to {p}", "walk"), ("driving directions to {p}", "drive"), ("transit directions to {p}", "transit"),
    ("how do i get to {p}", None), ("how can i get to {p}", None), ("how would i get to {p}", None), ("how do we get to {p}", None),
    ("how to get to {p}", None), ("what's the best way to {p}", None), ("what's the fastest way to get to {p}", None),
    ("whats the quickest route to {p}", None), ("show me the way to {p}", None), ("show me how to get to {p}", None),
    ("route to {p}", None), ("route me to {p}", None), ("map me to {p}", None), ("find me a route to {p}", None), ("help me get to {p}", None),
    ("which way to {p}", None), ("point me to {p}", None), ("open directions to {p}", None), ("i want directions to {p}", None),
    ("can you take me to {p}", None), ("could you get me directions to {p}", None), ("can you navigate to {p}", None),
    ("would you show me the way to {p}", None), ("directions for {p}", None), ("i need to get to {p} how do i get there", None),
    ("how do i walk to {p}", "walk"), ("how do i drive to {p}", "drive"), ("bus directions to {p}", "transit"),
    ("what's the way to {p}", None), ("get me directions to {p}", None), ("i need a route to {p}", None),
]
TAILS = [("", None)] * 6 + [(" on foot", "walk"), (" walking", "walk"), (" by foot", "walk"), (" by bus", "transit"), (" by train", "transit"),
                            (" on public transit", "transit"), (" by transit", "transit"), (" on the subway", "transit"), (" by car", "drive"),
                            (" driving", "drive")]
LEADS = [""] * 8 + ["hey amika ", "amika ", "ok ", "please ", "um ", "so ", "hey "]
ENDS = [""] * 8 + [" please", " thanks", " right now", " from here", " pls"]
TYPOS = {"directions": ["dirctions", "directons", "direcions", "direction"], "navigate": ["navagate", "naviagte", "navigat"],
         "take": ["tkae"], "route": ["rout"], "quickest": ["quikest"]}

WHERE = ["where am i", "where am I right now", "Where am I?", "what street am i on", "what street is this", "whats my location",
         "what's my current location", "what town is this", "what town am i in", "what city am i in", "where are we", "where are we right now",
         "tell me where i am", "do you know where i am", "what's the address here", "what address am i at", "where exactly am i",
         "hey amika where am i", "can you tell me where i am", "what road am i on", "which street am i on right now", "where is this",
         "what's this street called", "what part of town am i in"]

TALK = [
    "take me seriously", "take me back to when things were simple", "i need directions in life", "how do i get to sleep earlier",
    "how do i get over him", "how do i get to know her better", "show me the way you think", "i don't know where i am in life",
    "where am i going with this", "help me navigate this breakup", "help me navigate this conversation with my boss",
    "walk me through the recipe", "walk me through it", "you drive me crazy", "you drive me up the wall", "get me to stop worrying",
    "that movie will bring me to tears", "guide me through a breathing exercise", "don't lead me to believe that",
    "point me in the right direction with this essay", "route 66 was a great trip", "the directions on the box say twice a day",
    "i followed the directions and it still broke", "i got directions from my sister yesterday", "my mom took me to the airport last week",
    "he took me to the lake once", "where am i supposed to put this", "where am i wrong here", "how do i get to the next level in this game",
    "how do i get to yes with her", "how do i get there emotionally", "take me to church is a good song", "directions are hard for me",
    "i'm bad with directions", "what's the best way to tell her", "what's the fastest way to learn spanish", "show me how to get better at this",
    "help me get to the bottom of this", "i need to get to bed", "get me to a better place mentally", "take me away from all this",
    "which way should i go with this decision", "map out my week with me", "i want to go home", "i wish someone would take me to the beach",
    "where am i in the queue", "where are we on the budget", "where are we with the plan", "i took the train station photos yesterday",
    "navigate office politics for me", "how do i get to a point where i trust people", "can you take me through my day",
    "walk me through what happened", "drive safe she said", "the way to her heart is food", "what's the way forward for us",
    "how can i get to be more patient", "bring me to my senses", "i need a route out of this job", "get me to laugh",
    "how do i get to inbox zero", "take me to task if i slack off", "how do i get to the point faster when i talk", "show me the way to forgive him",
    "where am i on my goals", "what town did you say she moved to", "how would i get to be like her", "point me to a good book",
    "lead me to water", "which way is up anymore", "directions never help me cook", "i was walking to the gym when she called",
    "we took the bus to the stadium last night", "remember when you said to take me to the vet", "how do we get to a decision",
    "help me get to sleep", "how do i get home from this mess i made", "what's the quickest way to calm down", "route me through your thinking",
    "where is this going", "where is this coming from", "where are we as a couple",
    # a second lot, written after the first held-out run (28 of 29 left alone) and before any run on them
    "what's the best way to say sorry", "what's the easiest way to save money", "show me the way to be kinder to myself",
    "whats the right way to ask for a raise", "i need a way to relax", "find me a way to tell him no", "which way to go on this",
    "how do i get to a healthier weight", "how can i get to the truth", "how do we get to a compromise", "get me to the weekend",
    "take me to the moon", "take me to a happier time", "take me through the plan again", "drive me to do better",
    "guide me to a decision", "lead me to the right answer", "point me to what matters", "bring me to speed on the news",
    "directions on how to bake bread", "any directions for this medication", "give me directions for assembling the shelf",
    "i need directions for the test tomorrow", "navigate to the settings page for me", "route my calls to voicemail",
    "the route to success is slow", "map me a study plan", "help me get to five thousand steps", "help me get to the end of this book",
    "show me how to get to level ten", "how to get to know someone new", "where am i headed in my career", "where are we going for dinner",
    "what street did i grow up on", "what town was that movie set in", "walk me to the end of this thought", "i walked to the pharmacy this morning",
    "she said take me to the hospital and i panicked", "start navigating your feelings he told me", "how do i go to sleep without my phone",
]


def said(frame, place, tail, lead, end, style):
    s = lead + frame.format(p=place) + tail + end
    if style == "dictated": return s.lower().replace("'", "").replace("?", "")
    if style == "typo":
        for word, bad in TYPOS.items():
            if word in s.split():
                return s.replace(word, R.choice(bad), 1)
        return s
    return s[0].upper() + s[1:] + R.choice(["", "", "?", "."])


rows, seen = [], set()
def add(row):
    if row["said"].lower() in seen: return
    seen.add(row["said"].lower())
    row["split"] = "held" if int(hashlib.sha1(row["said"].encode()).hexdigest(), 16) % 4 == 0 else "dev"
    rows.append(row)

while sum(r["kind"] == "way" for r in rows) < 480:
    (frame, fmode), (place, target), (tail, tmode) = R.choice(FRAMES), R.choice(PLACES), R.choice(TAILS)
    if fmode and tmode and fmode != tmode: continue
    style = R.choice(["typed", "typed", "dictated", "dictated", "typo"])
    if style == "dictated": target = target.replace("'", "")  # as said: dictation here drops the apostrophe
    add({"said": said(frame, place, tail, R.choice(LEADS), R.choice(ENDS), style), "kind": "way", "target": target,
         "mode": fmode or tmode or "drive", "style": style})
for w in WHERE: add({"said": w, "kind": "where"})
for t in TALK: add({"said": t, "kind": "talk"})
here = os.path.dirname(os.path.abspath(__file__))
open(os.path.join(here, "ways.jsonl"), "w").write("".join(json.dumps(r, ensure_ascii=False) + "\n" for r in rows))
for kind in ("way", "where", "talk"):
    print(kind, sum(r["kind"] == kind and r["split"] == "dev" for r in rows), "dev", sum(r["kind"] == kind and r["split"] == "held" for r in rows), "held")
